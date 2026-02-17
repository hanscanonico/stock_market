# frozen_string_literal: true

require "rails_helper"

RSpec.describe Index, type: :model do
  it_behaves_like "an asset subclass", :index, "index"
end
