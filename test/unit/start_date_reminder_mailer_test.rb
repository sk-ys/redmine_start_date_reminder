# frozen_string_literal: true

require File.expand_path('../../test_helper', __FILE__)

class StartDateReminderMailerTest < ActiveSupport::TestCase
  fixtures :projects, :users, :email_addresses, :trackers, :issue_statuses,
           :issues, :enumerations

  def setup
    ActionMailer::Base.deliveries.clear

    @user = User.find(1)
    @cc_user = User.find(2)
    @project = Project.find(1)
    @status = IssueStatus.first
    @issue = Issue.create!(
      project: @project,
      tracker: Tracker.first,
      status: @status,
      subject: 'Test Issue for Mailer',
      author: @user,
      start_date: Date.today + 5
    )

    Setting.plugin_redmine_start_date_reminder = {
      'reminder_email_subject' => '',
      'reminder_email_body_introduction' => ''
    }
  end

  def teardown
    @issue.destroy
  end

  # --- デフォルト件名 ---

  def test_remind_start_date_uses_default_subject_when_template_is_empty
    mail = StartDateReminderMailer.remind_start_date(@user, [], @issue, 5).deliver_now
    assert_match "[#{@project.name} - #{@issue.tracker.name} ##{@issue.id}]", mail.subject
    assert_match @issue.subject, mail.subject
  end

  # --- カスタム件名テンプレート ---

  def test_remind_start_date_uses_custom_subject_template
    Setting.plugin_redmine_start_date_reminder['reminder_email_subject'] = 'Reminder: %{issue_id} starts in %{days_before} days'
    mail = StartDateReminderMailer.remind_start_date(@user, [], @issue, 5).deliver_now
    assert_equal "Reminder: #{@issue.id} starts in 5 days", mail.subject
  end

  def test_remind_start_date_falls_back_to_default_subject_on_invalid_keyword
    Setting.plugin_redmine_start_date_reminder['reminder_email_subject'] = 'Reminder: %{invalid_keyword}'
    mail = StartDateReminderMailer.remind_start_date(@user, [], @issue, 5).deliver_now
    assert_match "[#{@project.name} - #{@issue.tracker.name} ##{@issue.id}]", mail.subject
  end

  # --- テンプレートキーワード展開 ---

  def test_remind_start_date_expands_all_keywords_in_subject
    template = '%{days_before}-%{issue_id}-%{issue_subject}-%{issue_status}-%{issue_start_date}-%{issue_project_name}-%{issue_tracker_name}'
    Setting.plugin_redmine_start_date_reminder['reminder_email_subject'] = template
    mail = StartDateReminderMailer.remind_start_date(@user, [], @issue, 5).deliver_now
    assert_match '5', mail.subject
    assert_match @issue.id.to_s, mail.subject
    assert_match @issue.subject, mail.subject
    assert_match @issue.status.name, mail.subject
    assert_match @project.name, mail.subject
    assert_match @issue.tracker.name, mail.subject
  end

  # --- 宛先・CC ---

  def test_remind_start_date_sets_to_address
    mail = StartDateReminderMailer.remind_start_date(@user, [], @issue, 5).deliver_now
    assert_equal [@user.mail], mail.to
  end

  def test_remind_start_date_sets_cc_addresses
    mail = StartDateReminderMailer.remind_start_date(@user, [@cc_user], @issue, 5).deliver_now
    assert_equal [@user.mail], mail.to
    assert_equal [@cc_user.mail], mail.cc
  end

  def test_remind_start_date_with_empty_cc
    mail = StartDateReminderMailer.remind_start_date(@user, [], @issue, 5).deliver_now
    assert_empty mail.cc.to_a
  end
end
