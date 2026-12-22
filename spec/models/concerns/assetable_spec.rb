# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assetable do
  it "reads the prices of its asset" do
    price = create(:stock_value)

    expect(price.asset.assetable.asset_values).to eq([price])
  end

  describe ".category_name" do
    it "is implemented by each concrete assetable type" do
      Asset.asset_classes.each do |klass|
        expect(klass.category_name).to be_present
      end
    end

    it "raises NotImplementedError for a type that does not implement it" do
      dummy = Class.new do
        def self.name = "Dummy"
        extend Assetable::ClassMethods
      end

      expect { dummy.category_name }.to raise_error(NotImplementedError, /Dummy/)
    end
  end
end
