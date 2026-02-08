# Rails Project Guide

## Commands
- Setup: `bin/setup`
- Run App: `bin/dev`
- Tests: `bundle exec rspec`
- Single spec: `bundle exec rspec spec/path/to_spec.rb:42`
- Linting: `bundle exec rubocop -A`
- Security scan: `bundle exec brakeman`

## Standards & Conventions
- **Ruby Version**: 3.3.4
- **Rails Version**: 8.0+
- **Database**: PostgreSQL
- **Views**: Hotwire (Turbo/Stimulus). Avoid custom JS unless necessary.
- **CSS**: Native CSS with design tokens in `00-design-tokens.css`
- **Pagination**: Use `Pagy` - `@pagy, @records = pagy(scope)`

## Code Organization
- **Services** (`app/services/`): Business logic with `self.call` pattern
- **Concerns**: Model concerns in `app/models/concerns/`, service concerns in `app/services/concerns/`

### Service Pattern
```ruby
class MyService
  def self.call(args)
    new(args).call
  end

  def initialize(args)
    @args = args
  end

  def call
    # return result
  end
end
```

## Authentication & Authorization
- **Devise** for authentication (with confirmable)
- **CanCanCan** for authorization
- User roles: `user` (default), `admin`
- Admin controllers inherit from `Admin::BaseController`

## Background Jobs
- **Sidekiq** with Redis
- Jobs in `app/jobs/`

## Testing Rules
- Use **RSpec** for all tests
- Use **FactoryBot** for test data
- New features need corresponding System Specs
- Use `find_each` for large dataset iteration in specs

## Domain Notes
- Stock data fetched via Python scripts (`venv/bin/python`)
- Asset categories: stock, index, crypto, forex, commodity, bond, interest_rate
- Symbol mappings in `app/models/concerns/symbols_names/`

## Important Notes
- **Strong Parameters** strictly enforced - never use `permit!`
- **Frozen string literals** in all files
- Prefer native Ruby over adding gems