# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::Etf, type: :model do
  it_behaves_like "an asset subclass", :etf, "etf"
end
