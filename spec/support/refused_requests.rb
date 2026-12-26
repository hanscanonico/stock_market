# frozen_string_literal: true

# Rails.cache counts nothing in the specs, so no limit is reached by itself.
module RefusedRequests
  def refuse_requests
    allow(Rack::Attack.configuration).to receive(:throttled?) do |request|
      request.env["rack.attack.match_data"] = { epoch_time: 0, period: 60 }
      yield(request)
    end
  end
end

RSpec.configure { |config| config.include RefusedRequests, type: :system }
