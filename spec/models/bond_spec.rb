# frozen_string_literal: true

require "rails_helper"

RSpec.describe Bond, type: :model do
  it_behaves_like "an asset subclass", :bond, "bond"
end
