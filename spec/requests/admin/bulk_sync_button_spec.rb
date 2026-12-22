# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Bulk sync buttons" do
  before { sign_in create(:user, :admin) }

  def on_page?(id, category: nil)
    get admin_instruments_path(category: category)
    response.parsed_body.at_css("[id='#{id}']").present?
  end

  def broadcast_target(category, only_synced)
    targets = []
    allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to) { |_stream, target:, **| targets << target }
    DailyAssetUpdateJob.perform_now(category: category, only_synced: only_synced)
    targets.sole
  end

  [false, true].product([nil, "stock"]).each do |only_synced, category|
    it "disables the button clicked for #{category || 'every category'}, with only_synced: #{only_synced}" do
      post sync_admin_instruments_path, params: { category: category, only_synced: only_synced }, as: :turbo_stream
      stream = response.parsed_body.at_css("turbo-stream[action=replace]")

      expect(stream.at_css("button")["disabled"]).to be_present
      expect(stream.at_css("div")["id"]).to eq(stream["target"])
      expect(on_page?(stream["target"], category: category)).to be(true)
    end
  end

  [false, true].each do |only_synced|
    context "with only_synced: #{only_synced}" do
      it "redraws the button of the synced category, and no other page's" do
        target = broadcast_target("commodity", only_synced)

        expect(on_page?(target, category: "commodity")).to be(true)
        expect(on_page?(target)).to be(false)
        expect(on_page?(target, category: "stock")).to be(false)
      end

      it "redraws the button of the unfiltered page after a sync of everything" do
        target = broadcast_target(nil, only_synced)

        expect(on_page?(target)).to be(true)
        expect(on_page?(target, category: "nonsense")).to be(true)
        expect(on_page?(target, category: "stock")).to be(false)
      end
    end
  end
end
