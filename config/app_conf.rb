# Instead of using ENV variables in the code,
#   read them at startup and store them in this AppConf object.
# This allows to:
# - work with default values,
# - overwrite some values in a config/app_conf.local.rb file,
# - compare values type agnostic with the `.is?` method,
# - ensure that typos in the variable names are detected at 'compile' time
# - see all keys of externaly set values in one file
# and this all comes without the help of another dependency.

# ENV can be set anywhere on your local machine or the server.
# This is compatible with dotenv
# This allows to set default values in .env(.environment) files.
# And to overwrite some values in .env(.environment).local files, both locally and on production(-like) servers.

# EXAMPLES how to use this class:
#
# register :server_name
# register :api_base_url, default: "https://example.com/api"
# register :api_username, default: "development"
# register :api_password, default: "secret" # set default for development and test, not production
# register :db_name, required: true # ENV must be available
#
# This tries to read the ENV variables: SERVER_NAME, API_BASE_URL, API_USERNAME, API_PASSWORD, DB_NAME
#
# When an ENV is set, its value will be used.
# When an ENV is not set and a default is given, it will use the default.
# When an ENV is not set and no default is given, it will be nil.
# When an ENV is not set but it is required, it will raise an error.
#
# Access the objects in the code from anywhere like this:
# AppConf.server_name / AppConf.api_base_url ...

class AppConf
  # the main checkout's databases: done_development holds the real data
  MAIN_CHECKOUT_DB_NAMES = %w[done_development done_test].freeze

  class << self
    # sets instance variable with given name and value
    def set(var_name, value)
      instance_variable_set(:"@#{var_name}", value)
    end

    # creates getter method that reads the instance variable with given name
    # sets value from ENV variable
    #   or `default` value
    # will raise a KeyError on boot when `required: true` but ENV variable not set
    def register(var_name, default: nil, prefix: nil, required: false)
      define_singleton_method(var_name) { instance_variable_get(:"@#{var_name}") }

      env_name = [ prefix, var_name ].compact.join("_").upcase
      value = required ? ENV.fetch(env_name) : ENV.fetch(env_name, default)

      set(var_name, value)
    end

    # to compare a setting vs a value and 'ignore' type, no more Boolean or Number mis-comparisons
    def is?(var_name, other_value)
      public_send(var_name.to_sym).to_s == other_value.to_s
    end

    def production_env?
      is?(:environment, :staging) || is?(:environment, :production)
    end

    # `cat .git/HEAD` broke in a git worktree, where .git is a file rather than a
    #   directory, printing "cat: .git/HEAD: Not a directory" on every boot.
    #   `git rev-parse` handles worktrees and submodules on its own.
    #
    def env_and_version
      ref = production_env? ? git_output("rev-parse --short HEAD") : git_output("rev-parse --abbrev-ref HEAD")

      [ environment, ref ].compact.join("-")
    rescue StandardError
      environment
    end

    # follows DONE_DB_NAME, so one variable moves a worktree onto its own databases
    def default_db_name_test(env = ENV)
      env.key?("DONE_DB_NAME") ? "#{env.fetch('DONE_DB_NAME')}_test" : "done_test"
    end

    # a linked git worktree has a .git file, the main checkout a .git directory
    def worktree?(root = File.expand_path("..", __dir__))
      File.file?(File.join(root, ".git"))
    end

    # A worktree shares the Postgres server with the main checkout: it must not boot on its databases.
    def guard_worktree_databases!(worktree: worktree?)
      shared = [ done_db_name, done_db_name_test ] & MAIN_CHECKOUT_DB_NAMES
      return unless worktree && shared.any?

      raise KeyError, "a git worktree must not use #{shared.join(' and ')}, prefix the command with DONE_DB_NAME=done_wt_<branch>"
    end

    private

    def git_output(args)
      output = `git #{args} 2>/dev/null`.strip

      output.empty? ? nil : output
    end
  end

  # keep this register on top of all other commands
  #
  register :environment, default: ENV["RAILS_ENV"] || "development"

  register :debug, default: false # start console/server/specs with DEBUG=true for more logs and longer timeout

  register :done_host, default: "done.test", required: production_env?
  register :done_name, default: "done"
  register :done_port, default: environment == "test" ? 3334 : 3333
  register :done_version, default: env_and_version
  # entry dates are local dates, so "today" has to be resolved in a zone:
  #   the user's own (User#time_zone), this one without a user
  register :timezone, default: "Europe/Berlin"

  # Database setup
  register :done_db_host, default: "localhost", required: production_env?
  register :done_db_name, default: "done_#{environment}", required: production_env?
  register :done_db_name_test, default: default_db_name_test
  register :done_db_password, default: "", required: production_env?
  register :done_db_port, default: 5432, required: production_env?
  register :done_db_timeout_seconds, default: 5, required: production_env?
  register :done_db_username, default: "postgres", required: production_env?

  # determines the size of the DB connection pool and the puma threads
  register :rails_max_threads, default: 8
  register :rails_min_threads, default: 3
  # determines the size of the DB connection pool and the puma threads
  register :web_concurrency, default: 1
  # determines the number of proccesses for the active_job adapter solid_queue
  register :app_concurrency, default: 1
  # adds threads for solid_queue (needs 3 as a minumum for 1x schedule, 1x heartbeat and 1x (*n) worker)
  register :solid_queue_threads, default: 2 # we only add 2, as we have at least one available thread already
  # on production we should use: `bin/rails secret` to generate a secret
  register :secret_key_base, required: production_env?, default: "foofoobar123456"
  # Enable static file serving from the `/public` folder (turn off if using NGINX/Apache for it).
  register :rails_serve_static_files, default: true # Rails 7.2 default

  # Logs & Logging
  # rubocop:disable Lint/DuplicateBranch
  register :log_level, default: if is?(:debug, true)
                                  :debug
                                elsif is?(:environment, :development)
                                  :debug
                                elsif is?(:environment, :test)
                                  :warn
                                else
                                  :debug # ENV.fetch("RAILS_LOG_LEVEL", :info)
                                end
  # rubocop:enable Lint/DuplicateBranch
  register :log_target, default: production_env? ? $stdout : "log/#{environment}.log"

  # rack-timeout in seconds
  register :rack_timeout, default: is?(:debug, true) ? 300 : 6 # seconds

  # Mailer / Email, production is validated by config/mail_settings.rb
  register :mail_delivery_method, required: production_env?, default: "letter_opener_web"
  register :default_email_sender, required: production_env?, default: "from@example.com"

  # SMTP, port 587 enforces STARTTLS, port 465 uses implicit TLS
  register :smtp_address, required: production_env?
  register :smtp_port, default: 587
  register :smtp_domain, default: done_host # HELO domain
  register :smtp_username, required: production_env?
  register :smtp_password, required: production_env?
  register :smtp_authentication, default: "plain"

  # Impressum and privacy policy, see docs/runbooks/legal_pages.md
  register :legal_operator_name, required: production_env?
  register :legal_street, required: production_env?
  register :legal_city, required: production_env? # postal code and city
  register :legal_email, required: production_env?
  register :legal_phone
  register :legal_representative # for legal entities: "vertreten durch"
  register :legal_register # e.g. "Amtsgericht Berlin-Charlottenburg, HRB 12345"
  register :legal_vat_id
  register :legal_hosting_provider, required: production_env? # name and address
  register :legal_mail_provider, required: production_env? # name and address

  # external service configuration

  # S3 credentials
  # register :hetzner_s3_access_key_id, required: production_env?
  # register :hetzner_s3_bucket_name, required: production_env?
  # register :hetzner_s3_endpoint, default: "https://fsn1.your-objectstorage.com"
  # register :hetzner_s3_region, default: "eu-central"
  # register :hetzner_s3_secret_access_key, required: production_env?

  # ----------------------------------------------------------------------------

  # Don't add secrets as 'default' values in this file!
  #
  # Either set ENV vars for secrets on the server
  #   or for local usage add them to the following file, which is in .gitignore:
  #
  load "config/app_conf.local.rb" if !is?(:environment, :test) && File.exist?("config/app_conf.local.rb")
  #
  # inside use this syntax:
  #   AppConf.set :password, "secret"

  # after the local overrides, which may set the database names too
  guard_worktree_databases!
end
