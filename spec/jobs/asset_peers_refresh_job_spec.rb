# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetPeersRefreshJob do
  it "finds again what moves alike" do
    allow(Assets::PeersRefreshService).to receive(:call).and_return(3)
    allow(Rails.logger).to receive(:info)

    described_class.perform_now
    expect(Rails.logger).to have_received(:info).with("[AssetPeersRefreshJob] 3 assets have others that move like them")
  end
end
