# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class StartDateReminderTest < ActiveSupport::TestCase
  fixtures :projects, :users, :email_addresses, :trackers, :issue_statuses,
           :issues, :custom_fields, :custom_values, :watchers, :members, :roles, :member_roles,
           :enumerations

  def setup
    # Create custom fields
    @enabled_cf = IssueCustomField.create!(
      name: 'Start Date Reminder Enabled',
      field_format: 'bool',
      is_for_all: true,
      tracker_ids: Tracker.all.map(&:id)
    )
    @days_before_cf = IssueCustomField.create!(
      name: 'Reminder Days Before',
      field_format: 'int',
      is_for_all: true,
      tracker_ids: Tracker.all.map(&:id)
    )
    @target_user_cf = IssueCustomField.create!(
      name: 'Additional Reminder Recipients',
      field_format: 'user',
      is_for_all: true,
      tracker_ids: Tracker.all.map(&:id)
    )

    @status = IssueStatus.first
    @author = User.find(1)
    @assignee = User.find(2)
    @project = Project.find(1)

    # Disable Redmine's standard mail notifications to prevent setup emails from polluting deliveries
    User.where(id: [@author.id, @assignee.id]).update_all(mail_notification: 'none')
    @author.reload
    @assignee.reload

    @issue = Issue.create!(
      project: @project,
      tracker: Tracker.first,
      status: @status,
      subject: 'Test Issue',
      author: @author,
      assigned_to: @assignee,
      start_date: Date.today + 3
    )
    @issue.reload
    @issue.custom_field_values = {
      @enabled_cf.id => '1',
      @days_before_cf.id => '3'
    }
    @issue.save!

    Setting.plugin_redmine_start_date_reminder = {
      'start_date_reminder_enabled_cf_id' => @enabled_cf.id.to_s,
      'reminder_days_before_cf_id' => @days_before_cf.id.to_s,
      'reminder_email_target_user_custom_field_id' => @target_user_cf.id.to_s,
      'reminder_target_issue_status_ids' => [@status.id.to_s],
      'reminder_email_subject' => '',
      'reminder_email_body_introduction' => '',
      'reminder_email_target_types' => ['author'],
      'reminder_delivery_mode' => 'cc',
      'reminder_notification_frequency' => 'exact'
    }

    # Clear all emails accumulated during setup
    ActionMailer::Base.deliveries.clear
  end

  def teardown
    @enabled_cf.destroy
    @days_before_cf.destroy
    @target_user_cf.destroy
    @issue.destroy
  end

  def base_settings
    {
      'start_date_reminder_enabled_cf_id' => @enabled_cf.id.to_s,
      'reminder_days_before_cf_id' => @days_before_cf.id.to_s,
      'reminder_email_target_user_custom_field_id' => @target_user_cf.id.to_s,
      'reminder_target_issue_status_ids' => [@status.id.to_s],
      'reminder_email_subject' => '',
      'reminder_email_body_introduction' => '',
      'reminder_email_target_types' => ['author'],
      'reminder_delivery_mode' => 'cc',
      'reminder_notification_frequency' => 'exact'
    }
  end

  # --- send_reminders: 設定バリデーション ---

  def test_send_reminders_returns_early_if_no_target_types
    Setting.plugin_redmine_start_date_reminder = base_settings.merge('reminder_email_target_types' => [])
    StartDateReminder.send_reminders
    assert_equal 0, ActionMailer::Base.deliveries.size
  end

  def test_send_reminders_returns_early_if_no_target_statuses
    Setting.plugin_redmine_start_date_reminder = base_settings.merge('reminder_target_issue_status_ids' => [])
    StartDateReminder.send_reminders
    assert_equal 0, ActionMailer::Base.deliveries.size
  end

  def test_send_reminders_returns_early_if_enabled_cf_is_invalid
    Setting.plugin_redmine_start_date_reminder = base_settings.merge('start_date_reminder_enabled_cf_id' => '99999')
    StartDateReminder.send_reminders
    assert_equal 0, ActionMailer::Base.deliveries.size
  end

  def test_send_reminders_returns_early_if_days_before_cf_is_invalid
    Setting.plugin_redmine_start_date_reminder = base_settings.merge('reminder_days_before_cf_id' => '99999')
    StartDateReminder.send_reminders
    assert_equal 0, ActionMailer::Base.deliveries.size
  end

  # --- send_reminders: メール送信 ---

  def test_send_reminders_sends_email_on_exact_matching_day
    StartDateReminder.send_reminders
    assert_equal 1, ActionMailer::Base.deliveries.size
  end

  def test_send_reminders_does_not_send_email_on_non_matching_day
    @issue.update!(start_date: Date.today + 5)
    StartDateReminder.send_reminders
    assert_equal 0, ActionMailer::Base.deliveries.size
  end

  def test_send_reminders_skips_issue_with_reminder_disabled
    @issue.reload
    @issue.custom_field_values = { @enabled_cf.id => '0' }
    @issue.save!
    StartDateReminder.send_reminders
    assert_equal 0, ActionMailer::Base.deliveries.size
  end

  def test_send_reminders_skips_issue_without_start_date
    @issue.reload
    @issue.update!(start_date: nil)
    StartDateReminder.send_reminders
    assert_equal 0, ActionMailer::Base.deliveries.size
  end

  # --- notification_frequency: every_time ---

  def test_send_reminders_every_time_sends_within_configured_days
    Setting.plugin_redmine_start_date_reminder = base_settings.merge(
      'reminder_notification_frequency' => 'every_time'
    )
    @issue.reload
    @issue.update!(start_date: Date.today + 2)  # 2日後 (設定値3以下)
    StartDateReminder.send_reminders
    assert_equal 1, ActionMailer::Base.deliveries.size
  end

  def test_send_reminders_every_time_does_not_send_beyond_configured_days
    Setting.plugin_redmine_start_date_reminder = base_settings.merge(
      'reminder_notification_frequency' => 'every_time'
    )
    @issue.reload
    @issue.update!(start_date: Date.today + 5)  # 5日後 (設定値3を超える)
    StartDateReminder.send_reminders
    assert_equal 0, ActionMailer::Base.deliveries.size
  end

  # --- delivery_mode: cc ---

  def test_send_reminders_cc_mode_sends_one_email_with_multiple_recipients
    Setting.plugin_redmine_start_date_reminder = base_settings.merge(
      'reminder_email_target_types' => ['author', 'assigned_to'],
      'reminder_delivery_mode' => 'cc'
    )
    StartDateReminder.send_reminders
    assert_equal 1, ActionMailer::Base.deliveries.size
    mail = ActionMailer::Base.deliveries.first
    assert_equal [@author.mail], mail.to
    assert_includes mail.cc, @assignee.mail
  end

  # --- delivery_mode: individual ---

  def test_send_reminders_individual_mode_sends_separate_emails_per_recipient
    Setting.plugin_redmine_start_date_reminder = base_settings.merge(
      'reminder_email_target_types' => ['author', 'assigned_to'],
      'reminder_delivery_mode' => 'individual'
    )
    StartDateReminder.send_reminders
    assert_equal 2, ActionMailer::Base.deliveries.size
    recipients = ActionMailer::Base.deliveries.map { |m| m.to }.flatten
    assert_includes recipients, @author.mail
    assert_includes recipients, @assignee.mail
  end

  def test_send_reminders_individual_mode_sends_no_cc
    Setting.plugin_redmine_start_date_reminder = base_settings.merge(
      'reminder_email_target_types' => ['author', 'assigned_to'],
      'reminder_delivery_mode' => 'individual'
    )
    StartDateReminder.send_reminders
    ActionMailer::Base.deliveries.each do |mail|
      assert_empty mail.cc.to_a
    end
  end
end
