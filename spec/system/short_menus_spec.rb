# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Menus of short choices", :js do
  before { login_as create(:user) }

  after { clear_emulated_width }

  def cut_choices(*menus)
    menus.index_with { |menu| find_by_id(menu).then { cut_texts(it, it.text.split("\n")) } }.compact_blank
  end

  def on_one_line?(*fields) = fields.map { |field| find_by_id(field).rect.y }.uniq.one?

  { "English" => [nil, 375], "French" => [:fr, 412] }.each do |language, (locale, phone)|
    it "show them whole beside another field, in #{language}", :aggregate_failures do
      [phone, 1400].each do |width|
        emulate_width(width)

        visit investment_simulations_path(locale: locale)
        expect(cut_choices("frequency")).to be_empty
        expect(on_one_line?("amount", "frequency")).to be(true)

        visit screeners_path(locale: locale)
        expect(cut_choices("category", "sort")).to be_empty
        expect(on_one_line?("category", "sort")).to be(true)
      end
    end
  end

  it "take a line each where they can't both be whole", :aggregate_failures do
    emulate_width(360)
    visit screeners_path(locale: :fr)

    expect(cut_choices("category", "sort")).to be_empty
    expect(on_one_line?("category", "sort")).to be(false)
  end

  it "show a simulation's whole at every width, its fields two by two or on one line", :aggregate_failures do
    lines = [360, 520, 600, 667, 700, 900].index_with do |width|
      emulate_width(width)
      visit investment_simulations_path
      expect(cut_choices("frequency")).to be_empty, "at #{width} px"

      %w[amount frequency start_date end_date].map { |field| find_by_id(field).rect.y }.tally.values
    end

    expect(lines).to eq(360 => [2, 2], 520 => [2, 2], 600 => [2, 2], 667 => [2, 2], 700 => [4], 900 => [4])
  end
end
