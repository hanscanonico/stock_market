# frozen_string_literal: true

module Arena
  module Strategies
    # Holds the last list that its owner's AI assistant sent: docs/adr/0036-picks-from-an-ai-assistant.md.
    class AssistantPicks < Decided
      # A private record starts with its first purchase. Public rounds start together, whatever the picks wait for.
      def ready_on?(date)
        list = list_on(date)
        list.present? && (!@agent.continuous? || list.tradeable_by?(date))
      end

      def decided_after?(close_date, on:)
        close_date.present? && list_on(on).as_of > close_date
      end

      # An empty place stays in cash, so that a longer list finds money to buy with.
      def cash_parts(free_slots:, **)
        free_slots
      end

      private

      def ranked_ids(as_of) = list_on(as_of).pick_asset_ids
      def list_on(date) = @agent.decisions.in_effect_on(date)
    end
  end
end
