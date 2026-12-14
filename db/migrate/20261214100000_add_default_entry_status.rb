# The status of a new entry: the user's choice, overridden per project on the participation.
class AddDefaultEntryStatus < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :default_entry_status, :enum, enum_type: :entry_status, default: "todo", null: false
    add_column :participants, :default_entry_status, :enum, enum_type: :entry_status
  end
end
