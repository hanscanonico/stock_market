# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::Index, type: :model do
  it_behaves_like "an asset subclass", :index, "index"

  describe ".table_name" do
    it "uses 'indexes' as the table name" do
      expect(described_class.table_name).to eq("indexes")
    end
  end
end
