# frozen_string_literal: true

# M0: Resolve symbol collisions before delegated_type migration.
#
# Run via:  bin/rails runner db/data_migrations/0001_resolve_asset_symbol_collisions.rb
#
# Safe to run multiple times (idempotent). Run on production BEFORE db:migrate.

puts "=== M0: Resolving asset symbol collisions ==="

# 1. Delete Bond duplicates of treasury yield indices
# These symbols exist as both InterestRate and Bond; keep InterestRate, drop Bond.
treasury_symbols = %w[^FVX ^TNX ^IRX ^TYX]
treasury_symbols.each do |sym|
  bond = Assets::Bond.find_by(symbol: sym)
  next unless bond

  puts "Deleting Bond duplicate for #{sym} (id=#{bond.id}, #{bond.asset_values_count} values)..."
  bond.asset_values.delete_all
  bond.delete
  puts "  → Done."
end

# 2. Rename commodity symbols that collide with stocks
{
  "CL" => "CL=F",  # Crude Oil (conflicts with Colgate-Palmolive stock)
  "ZS" => "ZS=F"   # Soybeans (conflicts with Zscaler stock)
}.each do |old_sym, new_sym|
  commodity = Assets::Commodity.find_by(symbol: old_sym)
  next unless commodity

  puts "Renaming commodity #{old_sym} → #{new_sym}..."
  commodity.update!(symbol: new_sym)
  puts "  → Done."
end

# 3. Verify no cross-type symbol collisions remain (using old schema — assets table doesn't exist yet)
puts "\n=== Verifying no remaining collisions ==="
conn = ActiveRecord::Base.connection
result = conn.execute(<<~SQL)
  SELECT symbol, count(*) AS cnt
  FROM (
    SELECT symbol FROM stocks UNION ALL SELECT symbol FROM cryptos
    UNION ALL SELECT symbol FROM indexes UNION ALL SELECT symbol FROM foreign_exchanges
    UNION ALL SELECT symbol FROM commodities UNION ALL SELECT symbol FROM interest_rates
    UNION ALL SELECT symbol FROM bonds UNION ALL SELECT symbol FROM etfs
  ) all_syms
  GROUP BY symbol HAVING count(*) > 1
SQL
collisions = result.to_a

if collisions.any?
  collisions.each do |row|
    puts "COLLISION: #{row['symbol']} appears #{row['cnt']} times across tables"
  end
  raise "Symbol collisions remain — aborting. Fix manually before running migrations."
else
  puts "No collisions found. Safe to proceed with db:migrate."
end
