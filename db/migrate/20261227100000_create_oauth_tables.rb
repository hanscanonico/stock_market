# frozen_string_literal: true

# Doorkeeper's tables for the sign-in of AI assistants (ADR 0035).
class CreateOauthTables < ActiveRecord::Migration[8.1]
  def change
    create_applications
    create_access_tokens
    create_access_grants
  end

  private

  def create_applications
    create_table :oauth_applications do |t|
      t.string :name, null: false
      t.string :uid, null: false, index: { unique: true }
      t.string :secret
      t.text :redirect_uri, null: false
      t.string :scopes, null: false, default: ""
      t.boolean :confidential, null: false, default: true
      t.datetime :client_id_metadata_materialized_at

      t.timestamps
    end
  end

  def create_access_tokens
    create_table :oauth_access_tokens do |t|
      t.references :resource_owner, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :application, null: false, foreign_key: { to_table: :oauth_applications }
      t.string :token, null: false, index: { unique: true }
      t.string :refresh_token, index: { unique: true }
      t.integer :expires_in
      t.string :scopes
      t.text :resource
      t.datetime :created_at, null: false
      t.datetime :revoked_at
      t.string :previous_refresh_token, null: false, default: ""
      t.index %i[previous_refresh_token created_at], name: "index_oauth_access_tokens_on_previous_refresh_token"
    end
  end

  def create_access_grants
    create_table :oauth_access_grants do |t|
      t.references :resource_owner, null: false, foreign_key: { to_table: :users, on_delete: :cascade }
      t.references :application, null: false, foreign_key: { to_table: :oauth_applications }
      t.references :access_token
      t.string :token, null: false, index: { unique: true }
      t.integer :expires_in, null: false
      t.text :redirect_uri, null: false
      t.string :scopes, null: false, default: ""
      t.text :resource
      t.string :code_challenge
      t.string :code_challenge_method
      t.datetime :created_at, null: false
      t.datetime :revoked_at
    end
  end
end
