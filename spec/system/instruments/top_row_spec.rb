# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Top row of an instrument page", :js do
  before do
    gold = create(:commodity, symbol: "GC=F", name: "Gold")
    seed_asset_values(gold, [2.days.ago.to_date, 1.day.ago.to_date]) { { close: 50.0 } }
    login_as(create(:user, :pro), scope: :user)
  end

  after { clear_emulated_width }

  def visit_gold(width)
    emulate_width(width)
    visit instrument_path("GC=F", locale: :fr)
  end

  def have_names(*names) = have_css(".asset-topbar-actions a", exact_text: /\A(#{names.join('|')})\z/, count: names.size)

  it "keeps a long category and the buttons side by side on a phone" do
    visit_gold(390)

    back, buttons = [".asset-topbar-back", ".asset-topbar-actions"].map { |css| find(css).rect }
    tallest = all(".asset-topbar-actions > *").map { |button| button.rect.height }.max
    expect(buttons).to have_attributes(x: be >= back.x + back.width, height: tallest)
  end

  it "gives the buttons short names on a phone, and says all of them on a wider screen", :aggregate_failures do
    visit_gold(768)
    expect(page).to have_names("Stratégie", "Alerte")

    visit_gold(769)
    expect(page).to have_names("Tester une stratégie dessus", "Ajouter une alerte")
  end
end
