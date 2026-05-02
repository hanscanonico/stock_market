Perform a deep review of all uncommitted changes in the current repository.

## Steps

1. Run `git diff HEAD` to get all unstaged and staged changes (full diff)
2. Run `git status` to see the complete picture: modified, deleted, and untracked files
3. For any **untracked files** listed by `git status`, read their full content since they won't appear in the diff
4. Analyze every changed file thoroughly across these dimensions:

### Correctness
- Logic errors, off-by-one errors, wrong conditions
- Missing edge case handling
- Incorrect data flow or state mutations

### Security
- SQL injection, XSS, CSRF, mass assignment vulnerabilities
- Exposed secrets or credentials
- Insecure direct object references
- Any OWASP Top 10 concerns

### Rails / Project Conventions
- Strong parameters used correctly (never `permit!`)
- Business logic in services, not controllers or views
- No logic in views — data prepared in controllers
- Hotwire patterns: Stimulus uses `textContent`/`classList`, never `innerHTML` or DOM construction
- CSS uses design tokens (`var(--...)`) with no hardcoded hex/px fallbacks
- Frozen string literals present in Ruby files
- Service pattern followed (`self.call` + `initialize` + `call`)

### Code Quality
- DRY violations or unnecessary duplication
- Premature abstractions or over-engineering
- Dead code or unused variables
- N+1 queries or missing `.includes`

### Tests
- Are new features covered by specs?
- Do existing specs need updating for the changes?
- FactoryBot usage correct (`:stock_value` not `:asset_value`)

## Output Format

Group findings by file. For each file, list issues by severity:

- **Critical** — must fix before merging (security holes, broken logic)
- **Warning** — should fix (convention violations, missing tests, code smells)
- **Suggestion** — worth considering (minor improvements, style)

End with a one-paragraph overall assessment and a go/no-go recommendation.
