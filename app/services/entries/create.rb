module Entries
  # A new entry on the day of `date`, which is created along with it.
  #
  #   Entries::Create.call(project:, member:, date:, log:) # => #<data Entries::Result entry=#<Entry …>, saved=true>
  #
  class Create
    def self.call(project:, member:, date:, log:, status: nil, unlocked: false)
      day = project.days.find_or_initialize_by(org: project.org, date:)
      entry = Entry.new(org: project.org, member:, day:, log:, status: status || default_status(project, member))

      saved = Entries.open_day?(entry, unlocked:) && save(day, entry)

      Result.new(entry:, saved:)
    end

    # the participation's override, else the user's choice
    def self.default_status(project, member)
      member.participations.find_by(project:)&.default_entry_status || member.user.default_entry_status
    end
    private_class_method :default_status

    # an invalid entry or a failing history takes the new day along
    def self.save(day, entry)
      Entry.transaction do
        day.save!
        entry.create_with_history || raise(ActiveRecord::Rollback)
      end.present?
    end
    private_class_method :save
  end
end
