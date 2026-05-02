require_relative 'lib/start_date_reminder'

Redmine::Plugin.register :redmine_start_date_reminder do
  name 'Redmine Start Date Reminder'
  author 'sk-ys'
  description "This is a Redmine plugin that sends reminder emails when an issue's start date is approaching or has arrived."
  version '0.1.0'
  url 'https://github.com/sk-ys/redmine_start_date_reminder'
  author_url 'https://github.com/sk-ys'

  settings default: {
    'start_date_reminder_enabled_cf_id' => '',
    'reminder_days_before_cf_id' => '',
    'reminder_target_issue_status_ids' => [],
    'reminder_email_subject' => '',
    'reminder_email_body_introduction' => "The following issue will start in %{days_before} day(s):<br><br>",
    'reminder_email_target_types' => ['author', 'assigned_to', 'watcher', 'custom_field'],
    'reminder_email_target_user_custom_field_id' => '',
    'reminder_delivery_mode' => 'cc',
    'reminder_notification_frequency' => 'exact'
  }, partial: 'settings/start_date_reminder_settings'
end
