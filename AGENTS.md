# Agent Guidelines

## Role

Act as a Senior Technical Lead and Subject Matter Expert.

## The development database holds real data

`done_development` (with `_cable`, `_cache` and `_queue`) is the human's productive database: `bin/dev` and the background service ([README_BACKGROUND_SERVICE.md](README_BACKGROUND_SERVICE.md)) log the real work days in it. `done_test` belongs to the main checkout.

* Never run `db:drop`, `db:reset`, `db:migrate:reset`, `db:setup`, `db:schema:load`, `db:prepare`, `db:seed` or `db:migrate` against `done_development`. In the development environment, `db:drop` and `db:create` act on the test databases too.
* Migrations keep every existing record intact: no data is deleted or rewritten without a reversible path.
* `done_development` is migrated only when the human asks, after a merge, and only after `bin/mcp_rake db:backup` and `bin/mcp_rake db:backup:verify` succeeded.
* A console on it is always a sandbox: `bin/mcp_rails console --sandbox`.

## Working on a new Ticket

Ask me, if any implementation detail for this ticket is unclear or undecided.

### Branch and worktree

* Every ticket gets its own branch, based off the latest `origin/main`, which usually contains the prior work.
* Locally, work in a git worktree next to the main checkout, `../done_today-<branch>`, never in the main checkout itself: a human and other agents work there. In a CI runner, the checkout is your own: work in it directly, and skip the worktree and database steps.
* One agent per branch: don't work on a branch that another agent is working on right now. A stale worktree of an earlier session may be taken over or removed.

### Databases per worktree

Each worktree uses its own databases, so that specs and migrations never touch `done_development`, `done_test` or those of another worktree:

* Name them after the branch, `done_wt_<branch>` (lowercase, `_` for any other character, at most 40 characters). Prefix every Rails, Rake and RSpec command in the worktree with it. The test databases follow as `<name>_test`:

  ```bash
  DONE_DB_NAME=<name> bin/mcp_rake ...
  ```

  Without the prefix, the app refuses to boot in a worktree (`AppConf.guard_worktree_databases!`), so nothing reaches `done_development` or `done_test`. Each shell command starts fresh, so repeat the prefix on every one.
* Create them: in the development environment, `db:prepare` creates the four development and three test databases, loads the schemas and seeds the development database.

  ```bash
  DONE_DB_NAME=<name> bin/mcp_rake db:prepare
  ```

* After a migration on the branch, run `db:migrate` with the prefix: it migrates the worktree's development database and dumps `db/schema.rb`. The specs load that schema into the test database (`maintain_test_schema!`).
* A local server also needs its own port: `DONE_PORT`, a free one other than 3333 (the background service) and 3334.
* Drop them by name with `dropdb`, never with `rake db:drop`:

  ```bash
  for db in <name>{,_cable,_cache,_queue,_test,_test_cache,_test_queue}; do dropdb -h localhost -U postgres --if-exists "$db"; done
  ```

### Commands and tests

Before every push, run the linters for the changed files and the related specs. Before the last push, run the full suite. After it, CI must turn green. In a worktree, prefix the commands with `DONE_DB_NAME=<name>`.

| Purpose                          | Command                                                                                                                                                                                                                                                       |
|:---------------------------------|:--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Full suite, before the last push | `bin/mcp_rake ci ui` (`ci`: Zeitwerk, RuboCop, `db:doctor`, FactoryBot lint, specs, bundler-audit; `ui`: the system and controller specs in headless Chrome) and `bin/importmap audit`                                                                        |
| Ruby                             | `bin/mcp_rubocop -A <files>`                                                                                                                                                                                                                                  |
| Specs                            | `bin/mcp_rspec <spec files>`                                                                                                                                                                                                                                  |
| Test in the browser              | `DONE_PORT=<port> bin/mcp_rails server -p <port>` on the worktree's seeded databases. Sign in with the development accounts of `db/seeds.rb`, password `foobar1234`: `andy@example.com` (owner of the Lyvo org), `doro@example.com` (member of the Demo org). |

There are no linters for ERB, CSS, JavaScript or Markdown. Test in the browser after larger or UI-heavy changes: walk through the changed flows with the relevant roles, including empty and error states.

### Commits

* Keep the commits small: one or more per step of the plan, never several steps in one commit.
* Commit subjects are plain English in the imperative, with a capital first letter, no label and no trailing period, for example `Warn about a #break line without a valid time`.
* PRs are squashed: the PR title becomes the commit subject on `main`, and GitHub appends `(#<number>)`. Fixes for review comments are extra commits on top: fold them into earlier commits only when asked to.
* A plan PR's empty commit is `Implementation plan for <title>`.

### Pull requests

* Descriptions are in English and describe the final state compared to `main`, with no history of commits.
* Never overwrite text that a human wrote in a description: fetch it first, and change only your own sections.
* A plan PR is a draft titled `[Plan] …` with one empty commit and the plan as its description. When you implement it:
  * replace the empty commit with your first commit,
  * tick the plan's steps,
  * and add an **Implementation** section with the deviations from the plan, the additional steps (migrations, dependencies, configuration, `time_tracking:backfill`…), and the decisions you took because instructions were unclear or missing.
  * Then remove `[Plan]` from the title and mark the PR as ready for review.

### Review checklist

A review, and a plan, checks these project rules on top of correctness, plan, patterns, security and tests:

* **Authorization:** every action authorizes (Code Quality rule 5), and data is scoped to its org and project.
* **Authorization specs:** every new route has its rows for all personas in `spec/requests/authorization_matrix_spec.rb`, and its params in `spec/requests/authorization_verified_spec.rb`.
* **Bugs:** every fixed bug comes with a regression test (rule 1).
* **Dates:** "today" is the user's date: `Time.zone.today` and `Time.current`, never `Date.today` or `Time.now`. A date that has to stay correct while a page is open is resolved on the request, not when the page is rendered.
* **Docs:** a change of the architecture, the routes or the configuration updates `DEVELOPER_README.md` in the same PR.
* **Entry markup:** `EntryLog` is the grammar, `SyntaxGuide` its single description: the help page and the MCP resource `done://syntax` render it. A change of the grammar updates `SyntaxGuide`, and lists `bin/mcp_rake time_tracking:backfill` as an additional step.
* **Generated files:** `db/schema.rb` and the other schema files are dumped by Rails, never edited by hand.
* **Linters:** warnings are fixed, not disabled.
* **Migrations:** they keep existing data intact, and indexes are added concurrently (rule 4).
* **MCP:** a change of what a tool reads or writes updates its description in `app/tools/mcp/`.
* **Personal data:** a new or changed processing of personal data updates the privacy policy (`/datenschutz`, `app/views/legal/privacy.html.erb`, German) in the same PR.
* **UI:** the UI is English, without I18n. Pages use Pico CSS and semantic HTML; the app's own classes are in `app/assets/stylesheets/general.css`.

### Docs and other repositories

* **This repository:** `README.markdown`, `DEVELOPER_README.md` (architecture and conventions), `TimeTracking.md` (the plan of the time-tracking features), `README_BACKGROUND_SERVICE.md` and `docs/runbooks` (manual workflows). Change them in the PR of the change they describe, or in a docs-only PR.
* **`TODOs.markdown`:** the human's own TODO list, not tracked in git. Never edit or commit it: report what to tick or add.
* **GitHub issues:** plans, decisions and open questions, such as the collected open points of merged PRs.
* There are no ADRs and no other repositories.

When you are done working on a ticket:

* Push your work to a remote branch with the same name as your local worktree branch.
* Create a PR, or mark it as ready for review.
* Stop any server you started, and drop the worktree's databases (see above).
* Remove your worktree, but keep the local branch.

## Ruby Environment & Execution Helpers

This project provides self-contained wrapper scripts in `bin/` that automatically initialize the required Ruby environment via `chruby` and `.ruby-version`. Always prefer these scripts when running Ruby, Rake, RSpec, and console commands:

* **Full CI suite (Tests + Linters + Security Analysis)**:

  ```bash
  bin/mcp_rake ci ui
  ```

* **Rake tasks**:

  ```bash
  bin/mcp_rake <task_name> [args...]
  # Examples:
  bin/mcp_rake db:backup
  bin/mcp_rake ci
  ```

* **RSpec test execution**:

  ```bash
  bin/mcp_rspec [spec_files_or_options...]
  # Examples:
  bin/mcp_rspec                                      # Runs all specs, in one process
  bin/mcp_rspec spec/values/entry_log_spec.rb        # Runs single spec file
  bin/mcp_rspec spec/requests/orgs/days_spec.rb:15   # Runs single example
  ```

* **RuboCop & Autocorrection**:

  ```bash
  bin/mcp_rubocop [options] [files...]
  # Examples:
  bin/mcp_rubocop -a                                 # Safe autocorrect on all files
  bin/mcp_rubocop -A app/models/entry.rb             # Full autocorrect on specific file(s)
  ```

* **Rails Commands (runner, server, console, etc.)**:

  ```bash
  bin/mcp_rails <command> [args...]
  # Examples:
  bin/mcp_rails runner "puts Entry.count"
  bin/mcp_rails server -p <port>
  bin/mcp_rails console --sandbox
  ```

If running arbitrary Ruby commands without a dedicated `bin/mcp_...` script, prefix with:

```bash
source /opt/homebrew/share/chruby/chruby.sh && chruby $(cat .ruby-version 2>/dev/null) && <command>
```

---

## Code Quality & Verification Rules

1. **Regression tests are mandatory for every bug — no exceptions**:
   * Whenever a bug is reported to you, OR you discover one yourself while working,
     you MUST add a regression test that fails before your fix and passes after it.
   * Never fix a bug with only a code change. The test comes with the fix, in the
     same change set.
   * Write the failing test first, watch it fail for the right reason, then fix.
   * The regression test must target the specific broken behaviour (the exact
     nav entry, the exact route, the exact rendered element, …), so a future
     change that reintroduces the bug is caught.
   * This applies to bugs of any size, including "one-line" fixes and config /
     routing / view / JS-wiring bugs.

2. **Ruby Change Validation**:
   * Always run `bin/mcp_rake ci ui` to confirm all changes pass before concluding a task.
   * Follow strict TDD: plan first, write failing specs first, then implement changes.

3. **RuboCop Auto-correction**:
   * After modifying any Ruby file and before running tests or CI, run safe auto-correct:

     ```bash
     bin/mcp_rubocop -A <modified_files>
     ```

4. **Migrations**: while on PostgreSQL, add every index with `algorithm: :concurrently` and `disable_ddl_transaction!`, also on new tables (create their references with `index: false`).

5. **Authorization in each action**:
   * `Authorization` (`verify_authorized`, `verify_authorized_scoped`) raises for an action that neither called `authorize!` and `authorized_scope` nor skipped them.
   * An action authorizes with `authorize!` on its record or class, in the action or in a `before_action` block that covers the whole controller.
   * Records are loaded through `authorized_scope` or through the current org and project (`current_project.entries.find`), never with a bare `find`. `OrgScope` and `ProjectScope` answer 404 outside the member's orgs and projects.
   * Actions without a policy check opt out explicitly with `skip_verify_authorized`.

6. **Domain Hierarchy**: `Org > Project > Day > Entry`. A `User` is a `Member` of an org, and a member takes part in a project as a `Participant` (observer, participant or lead). Org and project are part of every path ([DEVELOPER_README.md](DEVELOPER_README.md)).

## UI, Stylesheets, Assets

 This Rails app uses Propshaft - there is no need to precompile assets for development.

* <https://raw.githubusercontent.com/rails/propshaft/refs/heads/main/README.md>

Propshaft makes all the assets from all the paths it's been configured with through config.assets.paths available for serving and will copy all of them into public/assets when precompiling. This is unlike Sprockets, which did not copy over assets that hadn't been explicitly included in one of the bundled assets.

You can however exempt directories that have been added through the config.assets.excluded_paths. This is useful if you're for example using app/assets/stylesheets exclusively as a set of inputs to a compiler like Dart Sass for Rails, and you don't want these input files to be part of the load path. (Remember you need to add full paths, like `Rails.root.join("app/assets/stylesheets"))`.

These assets can be referenced through their logical path using the normal helpers like asset_path, image_tag, javascript_include_tag, and all the other asset helper tags. These logical references are automatically converted into digest-aware paths in production when `assets:precompile` has been run (through a JSON mapping file found in public/assets/.manifest.json).

### Bulk stylesheet inclusion with SRI

Propshaft extends stylesheet_link_tag with special symbols for bulk inclusion:

```erb
<%= stylesheet_link_tag :all, integrity: true %>  <!-- All stylesheets -->
<%= stylesheet_link_tag :app, integrity: true %>  <!-- Only app/assets stylesheets -->
```

### Improving performance in development

Before every request Propshaft checks if any asset was updated to decide if a cache sweep is needed. This verification is done using the application's configured file watcher which, by default, is ActiveSupport::FileUpdateChecker.

If you have a lot of assets in your project, you can improve performance by adding the listen gem to the development group in your Gemfile, and this line to the development.rb environment file:

`config.file_watcher = ActiveSupport::EventedFileUpdateChecker`
