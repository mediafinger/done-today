module Orgs
  # The signed-in member overrides their account's default_entry_status for one project.
  #
  class DefaultEntryStatusesController < AppOrgBaseController
    before_action :set_current_project
    before_action { authorize! current_project, to: :create_entry? }

    def update
      participation = current_member.participations.find_by!(project: current_project)

      if participation.update(params.expect(participant: %i[default_entry_status]))
        redirect_to org_settings_path(current_org), notice: notice(participation)
      else
        redirect_to org_settings_path(current_org), alert: participation.errors.full_messages.to_sentence
      end
    end

    private

    def notice(participation)
      status = participation.default_entry_status
      return "New entries in #{current_project.name} start as #{status}." if status

      "New entries in #{current_project.name} start as #{current_user.default_entry_status}, your account's default."
    end
  end
end
