# frozen_string_literal: true

module SuperBowlWinners
  # Clubs of the old NFL that moved to the AFC in the 1970 merger. The rule's first version leaves them with the NFC.
  MOVED = ["Pittsburgh Steelers", "Baltimore Colts", "Indianapolis Colts"].freeze

  Winner = Data.define(:year, :team, :conference) do
    def first_conference = MOVED.include?(team) ? :nfc : conference
  end

  # Winners from before the merger stand under the conference that took over their league: NFL as NFC, AFL as AFC.
  ALL = [
    [1967, "Green Bay Packers", :nfc], [1968, "Green Bay Packers", :nfc], [1969, "New York Jets", :afc],
    [1970, "Kansas City Chiefs", :afc], [1971, "Baltimore Colts", :afc], [1972, "Dallas Cowboys", :nfc],
    [1973, "Miami Dolphins", :afc], [1974, "Miami Dolphins", :afc], [1975, "Pittsburgh Steelers", :afc],
    [1976, "Pittsburgh Steelers", :afc], [1977, "Oakland Raiders", :afc], [1978, "Dallas Cowboys", :nfc],
    [1979, "Pittsburgh Steelers", :afc], [1980, "Pittsburgh Steelers", :afc], [1981, "Oakland Raiders", :afc],
    [1982, "San Francisco 49ers", :nfc], [1983, "Washington", :nfc], [1984, "Los Angeles Raiders", :afc],
    [1985, "San Francisco 49ers", :nfc], [1986, "Chicago Bears", :nfc], [1987, "New York Giants", :nfc],
    [1988, "Washington", :nfc], [1989, "San Francisco 49ers", :nfc], [1990, "San Francisco 49ers", :nfc],
    [1991, "New York Giants", :nfc], [1992, "Washington", :nfc], [1993, "Dallas Cowboys", :nfc],
    [1994, "Dallas Cowboys", :nfc], [1995, "San Francisco 49ers", :nfc], [1996, "Dallas Cowboys", :nfc],
    [1997, "Green Bay Packers", :nfc], [1998, "Denver Broncos", :afc], [1999, "Denver Broncos", :afc],
    [2000, "St. Louis Rams", :nfc], [2001, "Baltimore Ravens", :afc], [2002, "New England Patriots", :afc],
    [2003, "Tampa Bay Buccaneers", :nfc], [2004, "New England Patriots", :afc], [2005, "New England Patriots", :afc],
    [2006, "Pittsburgh Steelers", :afc], [2007, "Indianapolis Colts", :afc], [2008, "New York Giants", :nfc],
    [2009, "Pittsburgh Steelers", :afc], [2010, "New Orleans Saints", :nfc], [2011, "Green Bay Packers", :nfc],
    [2012, "New York Giants", :nfc], [2013, "Baltimore Ravens", :afc], [2014, "Seattle Seahawks", :nfc],
    [2015, "New England Patriots", :afc], [2016, "Denver Broncos", :afc], [2017, "New England Patriots", :afc],
    [2018, "Philadelphia Eagles", :nfc], [2019, "New England Patriots", :afc], [2020, "Kansas City Chiefs", :afc],
    [2021, "Tampa Bay Buccaneers", :nfc], [2022, "Los Angeles Rams", :nfc], [2023, "Kansas City Chiefs", :afc],
    [2024, "Kansas City Chiefs", :afc], [2025, "Philadelphia Eagles", :nfc], [2026, "Seattle Seahawks", :nfc]
  ].map { |year, team, conference| Winner.new(year: year, team: team, conference: conference) }.freeze

  NEXT_GAME = Date.new(2027, 2, 14)
end
