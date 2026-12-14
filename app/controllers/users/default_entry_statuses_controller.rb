module Users
  class DefaultEntryStatusesController < ApplicationController
    # a setting of the signed-in user's own
    skip_verify_authorized
    skip_verify_authorized_scoped

    def update
      if current_user.update(default_entry_status_params)
        redirect_to edit_user_path, notice: "New entries start as #{current_user.default_entry_status}."
      else
        redirect_to edit_user_path, alert: current_user.errors.full_messages.to_sentence
      end
    end

    private

    def default_entry_status_params
      params.expect(user: %i[default_entry_status])
    end
  end
end
