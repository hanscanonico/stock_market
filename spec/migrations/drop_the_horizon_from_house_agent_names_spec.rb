# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261222150000_drop_the_horizon_from_house_agent_names")

RSpec.describe DropTheHorizonFromHouseAgentNames do
  def migrate(direction) = ActiveRecord::Migration.suppress_messages { described_class.new.public_send(direction) }

  it "renames the house's agents and nobody else's, and back" do
    house = create(:arena_agent, name: "Claude Opus (Two Weeks)", horizon: "two_weeks")
    member = create(:arena_agent, user: create(:user, :pro), name: "Mine (Week)", horizon: "week")

    expect { migrate(:up) }.to change { house.reload.name }.to("Claude Opus")
    expect(member.reload.name).to eq("Mine (Week)")
    expect { migrate(:down) }.to change { house.reload.name }.to("Claude Opus (Two Weeks)")
  end
end
