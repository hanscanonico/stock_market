# frozen_string_literal: true

module SymbolsNames
  module EtfNames
    NAMES = {
      # US Broad Market
      "SPY" => { name: "SPDR S&P 500 ETF Trust", currency: "USD" },
      "IVV" => { name: "iShares Core S&P 500 ETF", currency: "USD" },
      "VOO" => { name: "Vanguard S&P 500 ETF", currency: "USD" },
      "QQQ" => { name: "Invesco QQQ Trust", currency: "USD" },
      "VTI" => { name: "Vanguard Total Stock Market ETF", currency: "USD" },
      "IWM" => { name: "iShares Russell 2000 ETF", currency: "USD" },
      "DIA" => { name: "SPDR Dow Jones Industrial Average ETF", currency: "USD" },
      "SCHB" => { name: "Schwab US Broad Market ETF", currency: "USD" },
      "VV" => { name: "Vanguard Large-Cap ETF", currency: "USD" },
      "MGC" => { name: "Vanguard Mega Cap ETF", currency: "USD" },
      # International
      "EFA" => { name: "iShares MSCI EAFE ETF", currency: "USD" },
      "VEA" => { name: "Vanguard FTSE Developed Markets ETF", currency: "USD" },
      "EEM" => { name: "iShares MSCI Emerging Markets ETF", currency: "USD" },
      "VWO" => { name: "Vanguard FTSE Emerging Markets ETF", currency: "USD" },
      "ACWI" => { name: "iShares MSCI ACWI ETF", currency: "USD" },
      "VT" => { name: "Vanguard Total World Stock ETF", currency: "USD" },
      "IEFA" => { name: "iShares Core MSCI EAFE ETF", currency: "USD" },
      # Sector
      "XLK" => { name: "Technology Select Sector SPDR Fund", currency: "USD" },
      "XLF" => { name: "Financial Select Sector SPDR Fund", currency: "USD" },
      "XLE" => { name: "Energy Select Sector SPDR Fund", currency: "USD" },
      "XLV" => { name: "Health Care Select Sector SPDR Fund", currency: "USD" },
      "XLI" => { name: "Industrial Select Sector SPDR Fund", currency: "USD" },
      "XLY" => { name: "Consumer Discretionary Select Sector SPDR Fund", currency: "USD" },
      "XLP" => { name: "Consumer Staples Select Sector SPDR Fund", currency: "USD" },
      "XLU" => { name: "Utilities Select Sector SPDR Fund", currency: "USD" },
      "XLB" => { name: "Materials Select Sector SPDR Fund", currency: "USD" },
      "XLRE" => { name: "Real Estate Select Sector SPDR Fund", currency: "USD" },
      "XLC" => { name: "Communication Services Select Sector SPDR Fund", currency: "USD" },
      # Bonds / Fixed Income
      "AGG" => { name: "iShares Core US Aggregate Bond ETF", currency: "USD" },
      "BND" => { name: "Vanguard Total Bond Market ETF", currency: "USD" },
      "TLT" => { name: "iShares 20+ Year Treasury Bond ETF", currency: "USD" },
      "IEF" => { name: "iShares 7-10 Year Treasury Bond ETF", currency: "USD" },
      "SHY" => { name: "iShares 1-3 Year Treasury Bond ETF", currency: "USD" },
      "LQD" => { name: "iShares iBoxx Investment Grade Corporate Bond ETF", currency: "USD" },
      "HYG" => { name: "iShares iBoxx High Yield Corporate Bond ETF", currency: "USD" },
      "VCIT" => { name: "Vanguard Intermediate-Term Corporate Bond ETF", currency: "USD" },
      # Commodities
      "GLD" => { name: "SPDR Gold Shares", currency: "USD" },
      "IAU" => { name: "iShares Gold Trust", currency: "USD" },
      "SLV" => { name: "iShares Silver Trust", currency: "USD" },
      "USO" => { name: "United States Oil Fund", currency: "USD" },
      # Thematic / Active
      "ARKK" => { name: "ARK Innovation ETF", currency: "USD" },
      "ARKW" => { name: "ARK Next Generation Internet ETF", currency: "USD" },
      "ARKF" => { name: "ARK Fintech Innovation ETF", currency: "USD" },
      "ARKG" => { name: "ARK Genomic Revolution ETF", currency: "USD" },
      "JEPI" => { name: "JPMorgan Equity Premium Income ETF", currency: "USD" },
      "SCHD" => { name: "Schwab US Dividend Equity ETF", currency: "USD" },
      "VIG" => { name: "Vanguard Dividend Appreciation ETF", currency: "USD" },
      "DVY" => { name: "iShares Select Dividend ETF", currency: "USD" },
      "VYM" => { name: "Vanguard High Dividend Yield ETF", currency: "USD" },
      # European UCITS
      "IWDA.AS" => { name: "iShares Core MSCI World UCITS ETF", currency: "EUR" },
      "CSPX.L" => { name: "iShares Core S&P 500 UCITS ETF", currency: "GBP" },
      "EQQQ.L" => { name: "Invesco EQQQ NASDAQ-100 UCITS ETF", currency: "GBP" },
      "VWCE.DE" => { name: "Vanguard FTSE All-World UCITS ETF", currency: "EUR" },
      "SWRD.L" => { name: "SPDR MSCI World UCITS ETF", currency: "GBP" },
      "IUSQ.DE" => { name: "iShares MSCI ACWI UCITS ETF", currency: "EUR" },
      "XDWD.DE" => { name: "Xtrackers MSCI World Swap UCITS ETF", currency: "EUR" },
      "MWRD.L" => { name: "iShares MSCI World UCITS ETF", currency: "GBP" }
    }.freeze
  end
end
