# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::Crypto, type: :model do
  it_behaves_like "an asset subclass", :crypto, "crypto"
end
