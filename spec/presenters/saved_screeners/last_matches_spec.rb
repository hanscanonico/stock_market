# frozen_string_literal: true

require "rails_helper"

RSpec.describe SavedScreeners::LastMatches do
  def screener(*ids) = create(:saved_screener, last_matched_asset_ids: ids)

  it "names the assets of each search in the order they were found" do
    first, second, third = create_list(:stock, 3)
    one = screener(third.id, first.id)
    other = screener(second.id)

    expect(described_class.of([one, other]).transform_values(&:shown)).to eq(one => [third, first], other => [second])
  end

  it "counts those it doesn't name", :aggregate_failures do
    stub_const("#{described_class}::MOST", 2)
    ids = create_list(:stock, 5).map(&:id)
    matches = described_class.of([screener(*ids)]).values.sole

    expect(matches.shown.map(&:id)).to eq(ids.first(2))
    expect(matches.hidden_count).to eq(3)
  end

  it "names the next one in place of an asset deleted since" do
    stub_const("#{described_class}::MOST", 2)
    deleted, *kept = create_list(:stock, 4)
    found = screener(deleted.id, *kept.map(&:id))
    deleted.destroy!

    expect(described_class.of([found]).values.sole).to have_attributes(shown: kept.first(2), hidden_count: 1)
  end

  it "has nothing for a run that found nothing, or that came before the assets were kept" do
    expect(described_class.of([screener, create(:saved_screener)])).to eq({})
  end
end
