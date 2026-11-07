# frozen_string_literal: true

require "rails_helper"

# A wrong argument shape in config/recurring.yml fails silently in production. SolidQueue passes a trailing
# hash as kwargs (RecurringTask#arguments_with_kwargs), so each entry is one hash matching #perform.
RSpec.describe "Daily asset update schedule", type: :job do
  let(:schedule) do
    ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml"))
                                    .deep_symbolize_keys
                                    .fetch(:production)
  end

  let(:entries) { schedule.select { |_key, options| options[:class] == "DailyAssetUpdateJob" } }

  let(:defined_symbols) do
    Asset::CATEGORIES.map { |category| { symbol: "SYM-#{category}", name: category.titleize, category: category } }
  end

  before do
    allow(Turbo::StreamsChannel).to receive(:broadcast_replace_to)
    allow(Turbo::StreamsChannel).to receive(:broadcast_append_to)
    allow(Asset).to receive(:all_defined_symbols).and_return(defined_symbols)
  end

  it "schedules one entry per asset category" do
    categories = entries.each_value.map { |options| options[:args].first[:category] }

    expect(categories).to match_array(Asset::CATEGORIES)
  end

  it "passes a single hash of the keyword arguments the job accepts" do
    entries.each_value do |options|
      expect(options[:args].size).to eq(1)
      expect(options[:args].first.keys).to match_array(%i[locale category only_synced])
      expect(options[:args].first[:only_synced]).to be(false)
    end
  end

  it "collects every defined symbol of the scheduled category" do
    entries.each_value do |options|
      category = options[:args].first[:category]

      expect { DailyAssetUpdateJob.perform_now(**options[:args].first) }
        .to have_enqueued_job(SingleAssetUpdateJob)
        .with("SYM-#{category}", category.titleize, category, "fr", run_id: kind_of(Integer), history: :reread)
        .exactly(1).times
    end
  end
end
