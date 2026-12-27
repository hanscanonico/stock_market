# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Links of our emails" do
  let(:member) { create(:user) }

  it "ask a member to sign in on a device where they aren't, then lead to the page", :aggregate_failures do
    pages = [instruments_path(member: true), screeners_path(member: true), new_subscription_path(member: true),
             new_price_alert_path(member: true)]
    pages.each do |page|
      get page
      expect(response).to redirect_to(new_user_session_path)

      post user_session_path, params: { user: { email: member.email, password: member.password } }
      expect(response).to redirect_to(page)
      get page
      expect(response).to have_http_status(:ok)
      delete destroy_user_session_path
    end
  end

  it "change nothing for visitors, who see the pages open to all" do
    get instruments_path
    expect(response).to have_http_status(:ok)
  end
end
