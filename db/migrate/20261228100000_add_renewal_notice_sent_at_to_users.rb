# frozen_string_literal: true

class AddRenewalNoticeSentAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :renewal_notice_sent_at, :datetime
  end
end
