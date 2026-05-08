# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::Commodity, type: :model do
  it_behaves_like "an asset subclass", :commodity, "commodity"
end
