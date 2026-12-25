# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetGroup do
  { StockGroup => "stock", EtfGroup => "etf" }.each do |groups, category|
    describe groups do
      it "lists at least five assets a group, each once, that we import and that trade in dollars", :aggregate_failures do
        tracked = Asset.all_defined_symbols.select { |symbol| symbol[:category].to_s == category }.pluck(:symbol)

        listed = groups.all
        listed.each do |group|
          expect(group.symbols.size).to be >= 5, group.slug
          expect(group.symbols).to eq(group.symbols.uniq), group.slug
          expect(group.symbols - tracked).to be_empty, group.slug
          expect(group.symbols.map { |symbol| Asset.currency_for_symbol(symbol)[:currency] }.uniq).to eq(["USD"]), group.slug
        end
      end

      it "names and describes each group in both languages", :aggregate_failures do
        texts = I18n.available_locales.flat_map do |locale|
          I18n.with_locale(locale) { groups.all.flat_map { |group| [group.name, group.members] } }
        end

        expect(texts.uniq.size).to eq(groups.all.size * 4)
        expect(texts.grep(/translation missing/i)).to be_empty
      end

      it "holds no more assets than a list of live prices follows" do
        expect(groups.all.map { |group| group.symbols.size }.max).to be < LiveQuotes::PriceList::MOST
      end

      it "doesn't know other names" do
        expect { groups.find("tulips") }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end

  it "lists funds that trade in the US and don't multiply the move of a day", :aggregate_failures do
    symbols = EtfGroup.all.flat_map(&:symbols).uniq

    expect(symbols.grep(/\./)).to be_empty
    expect(symbols.grep(/\A(TQQQ|SQQQ|UPRO|SPXL|SOXL|TNA|QLD|SSO)\z/)).to be_empty
  end

  it "gives each group a name of its own, as they share the address of their live prices" do
    slugs = [*StockGroup.all, *EtfGroup.all].map(&:slug) + LiveQuotesController::GROUPS.keys

    expect(slugs).to eq(slugs.uniq)
  end
end
