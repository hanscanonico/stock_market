# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Account page", :js do
  include ActiveJob::TestHelper

  let(:user) { create(:user, email: "me@example.com") }

  before do
    login_as(user, scope: :user)
    accept_cookie_consent
  end

  after { clear_emulated_width }

  it "saves the form with Enter, not the button beside it that emails a link" do
    visit edit_user_registration_path
    fill_in "Current password", with: "password123\n"

    expect(page).to have_text("Your account has been updated successfully.")
  end

  it "emails a link to a member who forgot the password, and stays there", :aggregate_failures do
    visit edit_user_registration_path
    perform_enqueued_jobs do
      click_button "Forgot it? Email me a link to choose a new one"
      expect(page).to have_text("We sent you a link to choose a new password.").and have_css("h1", text: "Your account")
    end

    visit_link_of_last_email
    fill_in "New password", with: "new-password-1"
    click_button "Save password"
    expect(page).to have_text("Your password has been changed successfully.")
    expect(user.reload.valid_password?("new-password-1")).to be(true)
  end

  context "with an agent" do
    before { create(:arena_agent, :private_agent, user: user) }

    def email_pages = all("#emails li a").map(&:text)

    it "says where the emails are turned on and off, without those that come with Pro" do
      visit edit_user_registration_path

      expect(email_pages).to eq(["My alerts"])
    end

    context "with Pro" do
      let(:user) { create(:user, :pro) }

      it "adds the emails of saved searches and agents", :aggregate_failures do
        visit edit_user_registration_path

        expect(email_pages).to eq(["My alerts", "Saved searches", "My agents"])
        within("#emails") { click_link "My agents" }
        expect(page).to have_css("h1", text: "My agents")
      end

      it "leaves out the emails of agents once there is none" do
        user.arena_agents.destroy_all
        visit edit_user_registration_path

        expect(email_pages).to eq(["My alerts", "Saved searches"])
      end
    end
  end

  it "names an address that waits for its confirmation, and fits a small phone in French", :aggregate_failures do
    user.update_columns(locale: "fr", unconfirmed_email: "a.rather.long.address.that.never.breaks@example.com")
    emulate_width(320)
    visit edit_user_registration_path

    expect(page).to have_css(".form-notice", text: "Nous avons envoyé un lien à a.rather.long.address.that.never.breaks@example.com.")
    expect(page_overflow).to eq(0)
  end
end
