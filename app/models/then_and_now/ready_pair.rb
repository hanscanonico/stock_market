# frozen_string_literal: true

module ThenAndNow
  # A pair with its own address, words and share picture.
  ReadyPair = Data.define(:slug, :key, :newer, :older) do
    def self.find(slug) = ReadyPair::ALL.find { |pair| pair.slug == slug.to_s }

    # The last sessions beside those that led to a famous high, which the older start counts back from.
    def top? = older.counted?

    def to_param = slug
    def symbols = [newer.symbol, older.symbol].uniq
    def share_card = "then_and_now_#{key}"
  end

  ReadyPair::CHATGPT = Date.new(2022, 11, 30)
  ReadyPair::NETSCAPE = Date.new(1995, 8, 9)
  ReadyPair::TOP_SESSIONS = 400

  ReadyPair::ALL = [
    ReadyPair.new(slug: "ai-boom-vs-dot-com-bubble", key: "ai_boom",
                  newer: Start.on("^IXIC", ReadyPair::CHATGPT), older: Start.on("^IXIC", ReadyPair::NETSCAPE)),
    ReadyPair.new(slug: "nvidia-vs-cisco", key: "nvidia_cisco",
                  newer: Start.on("NVDA", ReadyPair::CHATGPT), older: Start.on("CSCO", ReadyPair::NETSCAPE)),
    ReadyPair.new(slug: "stock-market-vs-1929", key: "top_1929",
                  newer: Start.before("^GSPC", ReadyPair::TOP_SESSIONS),
                  older: Start.before("^GSPC", ReadyPair::TOP_SESSIONS, Date.new(1929, 9, 16))),
    ReadyPair.new(slug: "stock-market-vs-1987", key: "top_1987",
                  newer: Start.before("^GSPC", ReadyPair::TOP_SESSIONS),
                  older: Start.before("^GSPC", ReadyPair::TOP_SESSIONS, Date.new(1987, 8, 25)))
  ].freeze
end
