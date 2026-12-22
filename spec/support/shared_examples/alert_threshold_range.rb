# frozen_string_literal: true

RSpec.shared_examples "a threshold that fits its column" do |factory_name|
  let(:factory) { factory_name }

  def record_with(threshold)
    build(factory, threshold: threshold)
  end

  it "accepts every threshold numeric(20,8) can hold" do
    ["0", "-70", "70.5", "999999999999.99999999", "-999999999999.99999999"].each do |threshold|
      expect(record_with(threshold)).to be_valid, "expected #{threshold} to be accepted"
    end
  end

  it "rejects thresholds the column cannot hold, with the invalid error" do
    ["1000000000000", "2000000000000", "-2000000000000", "1e400", "999999999999.999999999", BigDecimal("NaN")].each do |threshold|
      record = record_with(threshold)
      expect(record).not_to be_valid
      expect(record.errors.details[:threshold]).to include(error: :invalid), "expected #{threshold} to be rejected"
    end
  end

  it "saves the largest threshold that fits" do
    record = record_with("999999999999.99999999")
    record.save!
    expect(record.reload.threshold).to eq(BigDecimal("999999999999.99999999"))
  end

  it "names the threshold in English and French" do
    record = record_with("2000000000000").tap(&:valid?)
    expect(record.errors.full_messages_for(:threshold)).to eq(["Threshold must be a number between -999,999,999,999 and 999,999,999,999"])
    I18n.with_locale(:fr) { expect(record.errors.full_messages_for(:threshold)).to eq(["Seuil doit être un nombre compris entre -999 999 999 999 et 999 999 999 999"]) }
  end
end
