# frozen_string_literal: true

# Personnalisation « Andromaque Conseil » de DocuSeal (édition gratuite, AGPL-3.0).
#
# Tout le code spécifique au fork est regroupé ici, avec :
#   - config/andromaque.yml          : valeurs par défaut (marque, expéditeur, textes des emails) ;
#   - app/views/andromaque/**        : surcharges de vues, prioritaires sur app/views (prepend_view_path) ;
#   - public/andromaque/**           : logo et favicons.
# Aucune vérification de licence ni fonction Pro/Enterprise n'est modifiée.
# Voir ANDROMAQUE.md.

require 'yaml'

module Andromaque
  KEYS = %w[
    brand_name tagline source_url mail_from reply_to logo_path logo_svg_path
    invitation_subject invitation_body
    reminder_subject reminder_body
    completed_subject completed_body
  ].freeze

  Config = Data.define(*KEYS.map(&:to_sym))

  DEFAULT_CONFIG_PATH = Rails.root.join('config/andromaque.yml').to_s
  VIEWS_PATH = Rails.root.join('app/views/andromaque').to_s

  # Alias de variables pour les emails, en plus des variables DocuSeal d'origine.
  NOM = /\{+nom\}+/i
  DOCUMENT = /\{+document\}+/i
  LIEN = /\{+lien\}+/i

  module_function

  def config
    @config ||= load_config
  end

  def reload!
    @config = load_config
  end

  # Ordre de priorité, clé par clé : ENV ANDROMAQUE_<CLÉ> > fichier ANDROMAQUE_CONFIG_PATH > config/andromaque.yml.
  # Dans les valeurs ENV, la séquence littérale « \n » est convertie en retour à la ligne.
  def load_config(env = ENV)
    data = read_yaml(DEFAULT_CONFIG_PATH)
    data = data.merge(read_yaml(env['ANDROMAQUE_CONFIG_PATH'])) if env['ANDROMAQUE_CONFIG_PATH'].present?

    values = KEYS.to_h do |key|
      env_value = env["ANDROMAQUE_#{key.upcase}"]

      [key.to_sym, env_value.nil? ? data[key].to_s : env_value.gsub('\n', "\n")]
    end

    Config.new(**values)
  end

  def read_yaml(path)
    unless File.exist?(path)
      Rails.logger&.warn("[andromaque] Fichier de configuration introuvable : #{path}")

      return {}
    end

    data = YAML.safe_load_file(path)

    data.is_a?(Hash) ? data.transform_keys(&:to_s) : {}
  end

  # {document} et {lien} -> variables DocuSeal natives (ce qui permet à DocuSeal de détecter le lien
  # de signature et de ne pas en ajouter un second sous le texte).
  def expand_aliases(text)
    text.to_s.gsub(DOCUMENT, '{submission.name}').gsub(LIEN, '{submitter.link}')
  end

  def submitter_display_name(submitter)
    submitter.name.presence || submitter.email.presence || submitter.phone.to_s
  end

  # Un envoi est une relance si un email d'invitation a déjà été remis à ce signataire
  # (événement « send_email » créé après chaque envoi réussi par SendSubmitterInvitationEmailJob).
  def reminder?(submitter)
    SubmissionEvent.exists?(submitter_id: submitter.id, event_type: 'send_email')
  end

  def email_texts(kind)
    { subject: config.public_send(:"#{kind}_subject"), body: config.public_send(:"#{kind}_body") }
  end

  # Valeurs proposées par défaut dans l'interface DocuSeal (Paramètres > Personnalisation, « Modifier le message »)
  # tant que l'account n'a rien enregistré lui-même.
  def ui_defaults
    {
      AccountConfig::SUBMITTER_INVITATION_EMAIL_KEY => :invitation,
      AccountConfig::SUBMITTER_DOCUMENTS_COPY_EMAIL_KEY => :completed
    }.transform_values do |kind|
      texts = email_texts(kind)

      { 'subject' => expand_aliases(texts[:subject]), 'body' => expand_aliases(texts[:body]) }
    end
  end

  module ReplaceEmailVariablesPatch
    def call(text, submitter:, **kwargs)
      if text.present? && submitter
        name = Andromaque.submitter_display_name(submitter)
        name = ERB::Util.html_escape(name) if kwargs[:html_escape]

        text = Andromaque.expand_aliases(text).gsub(Andromaque::NOM) { name }
      end

      super
    end
  end

  module AccountConfigsPatch
    def find_or_initialize_for_key(account, key)
      config = super

      if config.new_record? && (defaults = Andromaque.ui_defaults[key])
        config.value = (config.value || {}).merge(defaults)
      end

      config
    end
  end

  # Priorité des textes d'emails aux signataires :
  #   1. message saisi à l'envoi, textes du modèle, ou modèle d'email enregistré dans les paramètres DocuSeal ;
  #   2. à défaut, textes Andromaque (config/andromaque.yml + ENV).
  module SubmitterMailerPatch
    def invitation_email(submitter)
      @andromaque_kind = Andromaque.reminder?(submitter) ? :reminder : :invitation

      super

      andromaque_apply_subject!(submitter)
    end

    def documents_copy_email(submitter, to: nil, sig: false)
      @andromaque_kind = :completed

      super

      andromaque_apply_subject!(submitter)
    end

    private

    def fetch_config_email_body(email_config, submitter = nil)
      body = super

      return body if body.present? || @andromaque_kind.nil?

      text = Andromaque.email_texts(@andromaque_kind)[:body]

      return body if text.blank?

      @andromaque_default_used = true

      Andromaque.expand_aliases(text)
    end

    def andromaque_apply_subject!(submitter)
      return unless @andromaque_default_used
      return if @subject.present? || @email_config&.value&.dig('subject').present?

      subject = Andromaque.email_texts(@andromaque_kind)[:subject]

      message.subject = ReplaceEmailVariables.call(subject, submitter:) if subject.present?
    end

    def from_address_for_submitter(submitter)
      original = super

      Andromaque.config.mail_from.presence || original
    end

    # Une adresse de réponse explicitement définie (signataire, modèle, paramètres) reste prioritaire.
    # Sinon, on n'expose pas l'adresse de l'utilisateur qui a créé l'envoi : reply_to configuré, ou rien
    # (les réponses partent alors vers mail_from).
    def build_submitter_reply_to(submitter, email_config: nil, documents_copy_email: nil)
      explicit = submitter.preferences['reply_to'].presence ||
                 (documents_copy_email && submitter.template&.preferences&.dig('documents_copy_email_reply_to').presence) ||
                 email_config&.value&.dig('reply_to').presence

      return super if explicit

      Andromaque.config.reply_to.presence
    end
  end
end

ActiveSupport.on_load(:action_controller_base) { prepend_view_path Andromaque::VIEWS_PATH }
ActiveSupport.on_load(:action_mailer) { prepend_view_path Andromaque::VIEWS_PATH }

Rails.application.config.to_prepare do
  Andromaque.reload!

  ReplaceEmailVariables.singleton_class.prepend(Andromaque::ReplaceEmailVariablesPatch) unless
    ReplaceEmailVariables.singleton_class <= Andromaque::ReplaceEmailVariablesPatch
  AccountConfigs.singleton_class.prepend(Andromaque::AccountConfigsPatch) unless
    AccountConfigs.singleton_class <= Andromaque::AccountConfigsPatch
  SubmitterMailer.prepend(Andromaque::SubmitterMailerPatch) unless SubmitterMailer <= Andromaque::SubmitterMailerPatch

  ApplicationMailer.default(from: Andromaque.config.mail_from) if Andromaque.config.mail_from.present?
end
