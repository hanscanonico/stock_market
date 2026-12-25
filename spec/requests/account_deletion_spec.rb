# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Deleting an account" do
  let(:main) { Capybara.string(response.body).find("main") }

  before { sign_in user }

  shared_examples "an account that can be deleted" do
    it "deletes it and signs out", :aggregate_failures do
      get edit_user_registration_path
      expect(main).to have_button("Delete my account")

      delete user_registration_path
      expect(response).to redirect_to(root_path)
      expect(User.exists?(user.id)).to be(false)

      get edit_user_registration_path
      expect(response).to redirect_to(new_user_session_path)
    end
  end

  context "with a subscription that renews" do
    let(:user) { create(:user, :with_stripe) }

    it "asks to cancel it first, and leads to the billing page", :aggregate_failures do
      get edit_user_registration_path
      expect(main).to have_text("Cancel the subscription first, then come back to delete your account.")
      expect(main).to have_button("Manage billing", count: 2)
      expect(main).to have_no_button("Delete my account")
    end

    it "keeps the account if a page opened earlier still asks for it", :aggregate_failures do
      delete user_registration_path

      expect(response).to redirect_to(edit_user_registration_path).and have_http_status(:see_other)
      expect(flash[:alert]).to start_with("A payment can still be taken for your Pro subscription.")
      expect(User.exists?(user.id)).to be(true)
    end
  end

  context "with a payment that failed and will be tried again until the canceled subscription ends" do
    let(:user) { create(:user, :with_stripe, subscription_status: "past_due", subscription_cancel_at: 10.days.from_now) }

    it "keeps the account" do
      expect { delete user_registration_path }.not_to change(User, :count)
    end
  end

  context "with a subscription canceled for the end of the month" do
    let(:user) { create(:user, :with_stripe, subscription_cancel_at: 10.days.from_now) }

    it_behaves_like "an account that can be deleted"
  end

  context "without a subscription" do
    let(:user) { create(:user) }

    it_behaves_like "an account that can be deleted"
  end
end
