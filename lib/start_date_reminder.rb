module StartDateReminder
  def self.send_reminders
    base_params = summarize_base_parameters
    deliver_immediately = should_deliver_immediately?

    email_target_types = base_params[:email_target_types]
    if email_target_types.empty?
      Rails.logger.error "StartDateReminder: No email target types configured. Please set 'reminder_email_target_types' in plugin settings."
      return
    end

    target_status_ids = base_params[:target_status_ids]
    if target_status_ids.empty?
      Rails.logger.error "StartDateReminder: No target issue statuses configured. Please set 'reminder_target_issue_status_ids' in plugin settings."
      return
    end

    cf_validation_results = validate_custom_field_ids(
      base_params[:start_date_reminder_enabled_cf_id],
      base_params[:reminder_days_before_cf_id],
      base_params[:reminder_email_target_user_custom_field_id]
    )

    unless cf_validation_results[:enabled_cf]
      Rails.logger.error "StartDateReminder: Invalid custom field configuration for start date reminder enabled flag (must be a boolean issue custom field) [ID: #{base_params[:start_date_reminder_enabled_cf_id]}]"
      return
    end

    unless cf_validation_results[:days_before_cf]
      Rails.logger.error "StartDateReminder: Invalid custom field configuration for reminder days before (must be an integer or integer-list issue custom field) [ID: #{base_params[:reminder_days_before_cf_id]}]"
      return
    end

    if cf_validation_results[:email_target_user_cf] == false && email_target_types.include?('custom_field')
      Rails.logger.error "StartDateReminder: Invalid custom field configuration for email target users (must be a user issue custom field) [ID: #{base_params[:reminder_email_target_user_custom_field_id]}]"
      return
    end

    Issue.includes(:author, :assigned_to, :status, :watcher_users, :custom_values)
         .where(status_id: target_status_ids)
         .each do |issue|
      params = summarize_issue_parameters(
        issue,
        base_params[:start_date_reminder_enabled_cf_id],
        base_params[:reminder_days_before_cf_id],
        base_params[:reminder_email_target_user_custom_field_id]
      )

      next unless params[:enabled].to_s.downcase == 'true' || params[:enabled].to_s == '1'
      next if params[:days_before].blank?

      start_date = issue.start_date
      next unless start_date

      days_before_setting_array = params[:days_before].is_a?(Array) ? params[:days_before].map(&:to_i) : [params[:days_before].to_i]
      days_before = (start_date.to_date - Date.today).to_i

      should_notify =
        if base_params[:notification_frequency] == 'every_time'
          days_before >= 0 && days_before_setting_array.any? { |d| days_before <= d }
        else
          days_before_setting_array.include?(days_before)
        end

      if should_notify
        target_users = summarize_target_users(issue, email_target_types, params[:email_target_custom_users])

        if target_users.empty?
          Rails.logger.info "StartDateReminder: No target users found for issue ##{issue.id} - #{issue.subject}"
          next
        end

        if base_params[:delivery_mode] == 'individual'
          target_users.each do |user|
            if deliver_immediately
              StartDateReminderMailer.remind_start_date(user, [], issue, days_before).deliver_now
            else
              StartDateReminderMailer.remind_start_date(user, [], issue, days_before).deliver_later
            end
          end
        else
          to_user = target_users.first
          cc_users = target_users[1..-1] || []
          if deliver_immediately
            StartDateReminderMailer.remind_start_date(to_user, cc_users, issue, days_before).deliver_now
          else
            StartDateReminderMailer.remind_start_date(to_user, cc_users, issue, days_before).deliver_later
          end
        end
      end
    end
  end

  private

  def self.summarize_base_parameters
    {
      start_date_reminder_enabled_cf_id: Setting.plugin_redmine_start_date_reminder['start_date_reminder_enabled_cf_id'],
      reminder_days_before_cf_id: Setting.plugin_redmine_start_date_reminder['reminder_days_before_cf_id'],
      reminder_email_target_user_custom_field_id: Setting.plugin_redmine_start_date_reminder['reminder_email_target_user_custom_field_id'],
      target_status_ids: Setting.plugin_redmine_start_date_reminder['reminder_target_issue_status_ids'] || [],
      email_subject_template: Setting.plugin_redmine_start_date_reminder['reminder_email_subject'] || 'Start Date Reminder: %{issue_id} %{issue_subject}',
      email_body_introduction: Setting.plugin_redmine_start_date_reminder['reminder_email_body_introduction'] || "The following issue is approaching its start date:\n\n",
      email_target_types: Setting.plugin_redmine_start_date_reminder['reminder_email_target_types'] || [],
      delivery_mode: Setting.plugin_redmine_start_date_reminder['reminder_delivery_mode'] || 'cc',
      notification_frequency: Setting.plugin_redmine_start_date_reminder['reminder_notification_frequency'] || 'exact'
    }
  end

  def self.validate_custom_field_ids(enabled_cf_id, days_before_cf_id, email_target_user_custom_field_id)
    results = {:enabled_cf => false, :days_before_cf => false, :email_target_user_cf => false}

    enabled_cf = CustomField.find_by(id: enabled_cf_id)
    results[:enabled_cf] = enabled_cf.present? &&
        enabled_cf.class.to_s == 'IssueCustomField' &&
        enabled_cf.field_format == 'bool'

    days_before_cf = CustomField.find_by(id: days_before_cf_id)
    results[:days_before_cf] = days_before_cf.present? &&
        days_before_cf.class.to_s == 'IssueCustomField' &&
        (days_before_cf.field_format == 'int' || days_before_cf.field_format == 'list')

    email_target_user_cf = CustomField.find_by(id: email_target_user_custom_field_id)
    results[:email_target_user_cf] = email_target_user_cf.present? &&
        email_target_user_cf.class.to_s == 'IssueCustomField' &&
        email_target_user_cf.field_format == 'user'

    results
  end

  def self.summarize_issue_parameters(issue, enabled_cf_id, days_before_cf_id, email_target_user_custom_field_id)
    {
      enabled: issue.custom_field_value(enabled_cf_id.to_i),
      days_before: issue.custom_field_value(days_before_cf_id.to_i),
      email_target_custom_users: issue.custom_field_value(email_target_user_custom_field_id.to_i)
    }
  end

  def self.summarize_target_users(issue, target_types, custom_field_targets = [])
    users = []

    # Keep author and assignee at the front to preserve preferred TO ordering.
    users << issue.author if target_types.include?('author') && issue.author.is_a?(User)
    users << issue.assigned_to if target_types.include?('assigned_to') && issue.assigned_to.is_a?(User)

    target_types.each do |target|
      case target
      when 'watcher'
        users.concat(issue.notified_watchers)
      when 'custom_field'
        users.concat(resolve_custom_field_target_users(custom_field_targets))
      end
    end

    users.compact.uniq
  end

  def self.resolve_custom_field_target_users(custom_field_targets)
    return [] if custom_field_targets.blank?
    users = User.where(id: Array.wrap(custom_field_targets).map(&:to_i)).to_a
    users.compact.uniq
  end

  def self.should_deliver_immediately?
    force_immediate_delivery? ||
      Rails.env.development? ||
      Rails.env.test? ||
      ActiveJob::Base.queue_adapter.is_a?(ActiveJob::QueueAdapters::AsyncAdapter)
  end

  def self.force_immediate_delivery?
    %w[1 true yes on].include?(ENV['START_DATE_REMINDER_FORCE_IMMEDIATE'].to_s.downcase)
  end
end
