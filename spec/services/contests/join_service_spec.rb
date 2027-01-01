# frozen_string_literal: true

require "rails_helper"

RSpec.describe Contests::JoinService do
  include ActiveSupport::Testing::TimeHelpers

  let(:picks) { Array.new(5) { create(:stock, current_price_date: Date.new(2026, 12, 31)).id } }

  def join(contest, nickname)
    described_class.call(contest: contest, attributes: { nickname: nickname, asset_ids: picks },
                         user: nil, consented: false)
  end

  before { travel_to(Time.zone.local(2027, 1, 2, 12)) }

  it "takes a 30th player and refuses a 31st", :aggregate_failures do
    contest = create(:contest, starts_on: Date.new(2027, 1, 4))
    create_list(:contest_player, Contest::MAX_PLAYERS - 1, contest: contest, asset_ids: picks)
    expect(join(contest, "Thirty")).to be_persisted
    refused = join(contest, "Thirty-one")
    expect(refused).not_to be_persisted
    expect(refused.errors.full_messages).to eq(["This contest already has its 30 players."])
  end

  context "with two friends joining the 30th place at the same moment" do
    self.use_transactional_tests = false

    let!(:contest) { create(:contest, starts_on: Date.new(2027, 1, 4)) }

    before { create_list(:contest_player, Contest::MAX_PLAYERS - 1, contest: contest, asset_ids: picks) }

    after do
      contest.destroy
      Asset.where(id: picks).find_each(&:destroy)
    end

    it "lets one in" do
      ready = Queue.new
      threads = %w[First Second].map do |nickname|
        Thread.new do
          ActiveRecord::Base.connection_pool.with_connection do
            ready.pop
            join(contest, nickname).persisted?
          end
        end
      end
      2.times { ready << true }
      expect(threads.map(&:value).tally).to eq(true => 1, false => 1)
      expect(contest.players.count).to eq(Contest::MAX_PLAYERS)
    end
  end
end
