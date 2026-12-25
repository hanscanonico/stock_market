# frozen_string_literal: true

# Who has led the Fed and the ECB, by their first day in office, from the two banks' own lists.
module CentralBankers
  # The head of the Fed has been its chairman since 1936, for four years at a time.
  FED = Presidencies.list(
    [
      ["Marriner Eccles", Date.new(1936, 2, 1)],
      ["Thomas McCabe", Date.new(1948, 4, 15)],
      ["William McChesney Martin", Date.new(1951, 4, 2)],
      ["Arthur Burns", Date.new(1970, 2, 1)],
      ["G. William Miller", Date.new(1978, 3, 8)],
      ["Paul Volcker", Date.new(1979, 8, 6)],
      ["Alan Greenspan", Date.new(1987, 8, 11)],
      ["Ben Bernanke", Date.new(2006, 2, 1)],
      ["Janet Yellen", Date.new(2014, 2, 3)],
      ["Jerome Powell", Date.new(2018, 2, 5)],
      ["Kevin Warsh", Date.new(2026, 5, 22)]
    ], Date.new(2030, 5, 22)
  )

  ECB = Presidencies.list(
    [
      ["Wim Duisenberg", Date.new(1998, 6, 1)],
      ["Jean-Claude Trichet", Date.new(2003, 11, 1)],
      ["Mario Draghi", Date.new(2011, 11, 1)],
      ["Christine Lagarde", Date.new(2019, 11, 1)]
    ], Date.new(2027, 2, 8)
  )
end
