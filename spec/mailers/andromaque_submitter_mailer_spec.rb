# frozen_string_literal: true

RSpec.describe SubmitterMailer, 'personnalisation Andromaque' do
  let(:account) { create(:account) }
  let(:user) { create(:user, account:) }
  let(:template) { create(:template, account:, author: user, name: 'Feuille de présence') }
  let(:submission) { create(:submission, :with_submitters, template:, created_by_user: user) }
  let(:submitter) { submission.submitters.first }

  before { submitter.update!(name: 'Camille Martin', email: 'stagiaire@example.com') }

  def html_of(mail)
    (mail.html_part || mail).body.decoded.force_encoding('UTF-8')
  end

  describe '#invitation_email' do
    it 'utilise les textes Andromaque par défaut' do
      mail = described_class.invitation_email(submitter)

      expect(mail.subject).to eq('Document à signer : Feuille de présence')
      expect(mail.from).to eq(['signature@andromaque-conseil.fr'])
      expect(mail[:from].display_names).to eq(['Andromaque Conseil'])
      expect(mail.reply_to).to be_nil

      html = html_of(mail)

      expect(html).to include('Bonjour Camille Martin,')
      expect(html).to include('vous invite à signer électroniquement le document « Feuille de présence »')
      expect(html).to include("/s/#{submitter.slug}")
      expect(html.scan("/s/#{submitter.slug}").size).to be <= 2 # texte + href, pas de second lien ajouté
      expect(html).to include(Andromaque.config.tagline)
      expect(html).to include(Andromaque.config.source_url)
      expect(html).to include('DocuSeal')
    end

    it 'replie {nom} sur l’email quand le nom est vide' do
      submitter.update!(name: '')

      html = html_of(described_class.invitation_email(submitter))

      expect(html).to include('Bonjour stagiaire@example.com,')
    end

    it 'envoie le texte de relance si une invitation a déjà été envoyée' do
      create(:submission_event, submission:, submitter:, event_type: 'send_email')

      mail = described_class.invitation_email(submitter)

      expect(mail.subject).to eq('Rappel : document à signer : Feuille de présence')
      expect(html_of(mail)).to include('est toujours en attente de votre signature')
    end

    it 'laisse la priorité au modèle d’email enregistré dans les paramètres DocuSeal' do
      create(:account_config, account:, key: AccountConfig::SUBMITTER_INVITATION_EMAIL_KEY,
                              value: { 'subject' => 'Sujet perso {template.name}', 'body' => 'Corps perso {submitter.link}' })

      mail = described_class.invitation_email(submitter)

      expect(mail.subject).to eq('Sujet perso Feuille de présence')
      expect(html_of(mail)).to include('Corps perso')
      expect(html_of(mail)).not_to include('vous invite à signer')
    end
  end

  describe '#documents_copy_email' do
    before do
      template.update!(preferences: { 'documents_copy_email_attach_documents' => false,
                                      'documents_copy_email_attach_audit' => false })
    end

    it 'utilise les textes Andromaque par défaut' do
      mail = described_class.documents_copy_email(submitter)

      expect(mail.subject).to eq('Votre document signé : Feuille de présence')
      expect(mail.from).to eq(['signature@andromaque-conseil.fr'])
      expect(html_of(mail)).to include('Merci pour votre signature')
    end
  end

  describe Andromaque do
    it 'lit les surcharges ENV, y compris les retours à la ligne échappés' do
      config = described_class.load_config('ANDROMAQUE_BRAND_NAME' => 'Autre marque',
                                           'ANDROMAQUE_INVITATION_BODY' => 'Ligne 1\nLigne 2')

      expect(config.brand_name).to eq('Autre marque')
      expect(config.invitation_body).to eq("Ligne 1\nLigne 2")
      expect(config.tagline).to eq('Andromaque Conseil · Conseil, formation et logiciels IA pour PME')
    end
  end
end
