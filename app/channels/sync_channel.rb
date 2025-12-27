# frozen_string_literal: true

class SyncChannel < ApplicationCable::Channel
  def subscribed
    stream_from "sync"
  end

  def unsubscribed
    # Any cleanup needed when channel is unsubscribed
  end
end
