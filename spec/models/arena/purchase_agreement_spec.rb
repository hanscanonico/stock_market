# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::PurchaseAgreement do
  def row(models, beat, cases)
    Arena::PurchaseAgreementService::Row.new(models: models, cases: cases, beat: beat, change: 1, benchmark: 1)
  end

  def agreement(*rows) = described_class.new(rows, models: 3)

  it "compares what one model bought alone with what they all bought", :aggregate_failures do
    compared = agreement(row(1, 60, 157), row(2, 38, 75), row(3, 22, 55))

    expect(compared).to be_comparable
    expect([compared.alone.models, compared.together.models]).to eq([1, 3])
  end

  it "waits for twenty cases of each kind", :aggregate_failures do
    expect(agreement(row(1, 10, 20), row(3, 10, 20))).to be_comparable
    expect(agreement(row(1, 10, 20), row(3, 10, 19))).not_to be_comparable
    expect(agreement(row(1, 10, 20), row(2, 10, 20))).not_to be_comparable
    expect(agreement).not_to be_comparable
  end

  it "tells a gap that chance explains from one that it hardly does", :aggregate_failures do
    expect(agreement(row(1, 60, 157), row(3, 29, 55))).to be_within_chance # 1.9 standard errors
    expect(agreement(row(1, 60, 157), row(3, 30, 55))).not_to be_within_chance # 2.1
    expect(agreement(row(1, 60, 157), row(3, 11, 55))).not_to be_within_chance
    expect(agreement(row(1, 0, 20), row(3, 0, 20))).to be_within_chance
    expect(agreement(row(1, 0, 20), row(3, 20, 20))).not_to be_within_chance
  end
end
