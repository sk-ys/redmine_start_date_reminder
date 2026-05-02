class StartDateReminderMailer < Mailer
  def remind_start_date(user, cc_users, issue, days_before)
    @user = user
    @issue = issue

    params = {
        days_before: days_before,
        issue_id: issue.id,
        issue_subject: issue.subject,
        issue_status: issue.status.name,
        issue_start_date: issue.start_date,
        issue_project_name: issue.project.name,
        issue_tracker_name: issue.tracker.name
      }

    default_subject = "[#{issue.project.name} - #{issue.tracker.name} ##{issue.id}] "
      default_subject += "(#{issue.status.name}) " if Setting.show_status_changes_in_mail_subject?
      default_subject += issue.subject

    reminder_email_subject_template = Setting.plugin_redmine_start_date_reminder['reminder_email_subject'] || ''
    if reminder_email_subject_template.empty?
      subject = default_subject
    else
      subject = safe_template_expansion(reminder_email_subject_template, params, issue, 'subject', default_subject)
    end

    body_introduction_template = Setting.plugin_redmine_start_date_reminder['reminder_email_body_introduction'] || ""
    @email_body_introduction = safe_template_expansion(body_introduction_template, params, issue, 'body_introduction', "")

    mail(to: user, cc: cc_users, subject: subject)
  end

  private

  def safe_template_expansion(template, params, issue, field_name, default = nil)
    begin
      template % params
    rescue KeyError => e
      Rails.logger.warn("StartDateReminder: Invalid keyword in #{field_name} template for issue ##{issue.id}: #{e.message}")
      default
    rescue => e
      Rails.logger.error("StartDateReminder: Error expanding #{field_name} template for issue ##{issue.id}: #{e.message}")
      default
    end
  end
end
