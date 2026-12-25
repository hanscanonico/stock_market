# frozen_string_literal: true

module FedChairs
  class IndexPage < Presidents::IndexPage
    STUDY = "fed_chairs"
    LEADERS = { sp500: CentralBankers::FED, cac40: CentralBankers::ECB }.freeze
  end
end
