# frozen_string_literal: true

require "rails_helper"

RSpec.describe "www redirect", type: :request do
  before do
    allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new("production"))
  end

  it "redirects www to non-www with 301" do
    get "http://www.vantage-ledger.com/instruments"
    # scheme is preserved; in production force_ssl ensures https before this redirect fires
    expect(response).to redirect_to("http://vantage-ledger.com/instruments")
    expect(response).to have_http_status(:moved_permanently)
  end

  it "redirects www preserving path and query string" do
    get "http://www.vantage-ledger.com/instruments?search=apple"
    expect(response).to redirect_to("http://vantage-ledger.com/instruments?search=apple")
  end

  it "does not redirect requests on the canonical host" do
    get "http://vantage-ledger.com/instruments"
    expect(response).not_to have_http_status(:moved_permanently)
  end
end
