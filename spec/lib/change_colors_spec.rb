# frozen_string_literal: true

require "rails_helper"

# A view that picks them by the sign of the change colours one shown as 0.00%.
RSpec.describe "Colours and arrows of a change" do
  let(:hand_picked) { /["'](?:is-)?(?:pos|neg)(?:itive|ative)?["']|[▲▼]/ }

  let(:views) { Rails.root.glob("app/views/**/*.erb").to_h { |file| [file.relative_path_from(Rails.root).to_s, file.read] } }

  it "are never picked by hand in a view", :aggregate_failures do
    expect(views.values.grep(/change_direction/)).to be_present
    expect(views.select { |_, source| source.match?(hand_picked) }.keys).to be_empty
  end
end
