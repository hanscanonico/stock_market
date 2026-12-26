# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Page titles" do
  {
    ["/about", "en"] => "About | VantageLedger",
    ["/privacy", "en"] => "Privacy policy | VantageLedger",
    ["/support", "en"] => "Support | VantageLedger",
    ["/fr/support", "fr"] => "Support | VantageLedger",
    ["/about", "fr"] => "À propos | VantageLedger",
    ["/privacy", "fr"] => "Politique de confidentialité | VantageLedger",
    ["/users/sign_in", "en"] => "Sign in | VantageLedger",
    ["/users/sign_in", "fr"] => "Connexion | VantageLedger",
    ["/users/sign_up", "en"] => "Create a free account | VantageLedger",
    ["/users/password/new", "fr"] => "Réinitialiser votre mot de passe | VantageLedger",
    ["/users/password/edit?reset_password_token=abc", "en"] => "Reset your password | VantageLedger",
    ["/users/confirmation/new", "en"] => "Confirm your email | VantageLedger",
    ["/users/unlock/new", "en"] => "Unlock your account | VantageLedger"
  }.each do |(path, language), title|
    it "names the brand once on #{path} in #{language}" do
      get path, headers: { "Accept-Language" => language }

      expect(response.body).to include("<title>#{title}</title>")
    end
  end

  it "keeps the title of a form that is sent back with an error", :aggregate_failures do
    post user_registration_path, params: { user: { email: "" }, form_stamp: SignupBotTrap.stamp(now: 1.minute.ago) }

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("<title>Create a free account | VantageLedger</title>")
  end

  it "names the page where a new password is chosen" do
    get edit_user_password_path(reset_password_token: create(:user).send_reset_password_instructions)

    expect(response.body).to include("<title>Choose a new password | VantageLedger</title>")
  end

  context "with a member" do
    before { sign_in create(:user) }

    {
      "/users/edit" => "Your account",
      "/subscription/success" => "Your Pro plan",
      "/subscription/cancel" => "Checkout cancelled"
    }.each do |path, title|
      it "names #{path}" do
        get path

        expect(response.body).to include("<title>#{title} | VantageLedger</title>")
      end
    end
  end

  it "has every page set its own" do
    pages = Rails.root.glob("app/views/**/[^_]*.html.erb").reject { |view| view.to_s.match?(%r{/views/(layouts/|pwa/|searches/|.*mailer)}) }
    untitled = pages.reject { |view| view.read.match?(%r{set_seo|page_title|content_for :title|layout: "errors/page"}) }

    expect(untitled.map { |view| view.relative_path_from(Rails.root).to_s }).to be_empty
  end
end
