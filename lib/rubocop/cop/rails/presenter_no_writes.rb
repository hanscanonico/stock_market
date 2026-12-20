# frozen_string_literal: true

module RuboCop
  module Cop
    module Rails
      class PresenterNoWrites < Base
        MSG = "Presenters are read-side: move `%<method>s` into a service (see Presenter Pattern in CLAUDE.md)."

        RESTRICT_ON_SEND = %i[
          save save! update update! update_all update_attribute update_column update_columns
          create create! find_or_create_by find_or_create_by! create_or_find_by create_or_find_by!
          first_or_create first_or_create! insert insert! insert_all insert_all! upsert upsert_all
          destroy destroy! destroy_all delete delete_all touch toggle! increment! decrement!
          deliver_now deliver_later perform_now perform_later
        ].freeze

        def on_send(node)
          return if node.receiver.nil?

          add_offense(node.loc.selector, message: format(MSG, method: node.method_name))
        end
        alias on_csend on_send
      end
    end
  end
end
