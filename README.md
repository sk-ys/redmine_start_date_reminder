# Redmine Start Date Reminder

This is a Redmine plugin that sends reminder emails when an issue's start date is approaching or has arrived.

## Features

- Sends reminder emails automatically using a scheduled Rake task based on the number of days before an issue's start date
- Configurable via issue custom fields (no code changes required)
- Supports multiple recipients: author, assignee, watchers, and users specified in a custom field
- **Delivery mode**: send as a single email with CC, or send individual emails per recipient
- **Notification frequency**: notify only on the exact matching day, or notify every day within the configured days
- Customizable email subject and body introduction using template keywords

## Requirements

- Redmine 5.0 or later (tested on 6.1)
- Ruby 3.0 or later

## Installation

1. Clone or copy this plugin into your Redmine plugins directory:

    ```sh
    cd /path/to/redmine/plugins
    git clone https://github.com/sk-ys/redmine_start_date_reminder
    ```

2. Restart Redmine.

3. Configure the plugin at **Administration > Plugins > Redmine Start Date Reminder > Configure**.

## Setup

### Custom Fields

Create the following issue custom fields beforehand:

| Field | Type | Description |
|---|---|---|
| Start Date Reminder Enabled | Boolean | Controls whether the reminder is active for each issue |
| Reminder Days Before | Integer or List | Number(s) of days before the start date to send the reminder |
| Additional Reminder Recipients *(optional)* | User | Additional recipients specified per issue |

#### Start Date Reminder Enabled Field Example

<a href="docs/images/start_date_reminder_enabled_cf_settings_example.png">
  <img src="docs/images/start_date_reminder_enabled_cf_settings_example.png" width="300px" alt="Start Date Reminder Enabled Custom Field">
</a>

#### Reminder Days Before Field Example

<a href="docs/images/start_date_reminder_days_before_cf_settings_example.png">
  <img src="docs/images/start_date_reminder_days_before_cf_settings_example.png" width="300px" alt="Reminder Days Before Custom Field">
</a>

#### Additional Reminder Recipients Field Example

<a href="docs/images/additional_reminder_recipients_cf_settings_example.png">
  <img src="docs/images/additional_reminder_recipients_cf_settings_example.png" width="300px" alt="Additional Reminder Recipients Custom Field">
</a>

### Plugin Settings

Navigate to **Administration > Plugins > Redmine Start Date Reminder > Configure** and fill in:

| Setting | Description |
|---|---|
| Custom Field ID for Enabling Start Date Reminder | ID of the boolean custom field |
| Custom Field ID for Reminder Days Before Start Date | ID of the integer/list custom field |
| Target Issue Status | Issue statuses to include in the reminder check |
| Subject | Email subject template. Leave blank to use the default Redmine format |
| Body Introduction | Text shown at the top of the email body. Supports Textile/Markdown |
| Target Types | Who receives the reminder: author, assignee, watchers, custom field users |
| Custom Field ID for Target Users | ID of the user custom field (required when "Custom Field" is selected as a target type) |
| Delivery Mode | Send as a single email with CC, or send individual emails per recipient |
| Notification Frequency | Notify only on exact matching days, or notify every day within the configured days |

#### Plugin Settings Page Example

<a href="docs/images/plugin_settings_page_example.png">
  <img src="docs/images/plugin_settings_page_example.png" width="300px" alt="Plugin Settings Page">
</a>

### Template Keywords

The following keywords can be used in the **Subject** and **Body Introduction** fields:

| Keyword | Description |
|---|---|
| `%{days_before}` | Days until the start date |
| `%{issue_id}` | Issue ID |
| `%{issue_subject}` | Issue subject |
| `%{issue_status}` | Issue status name |
| `%{issue_start_date}` | Issue start date |
| `%{issue_project_name}` | Project name |
| `%{issue_tracker_name}` | Tracker name |

> Note：Invalid keywords are highlighted in real time in the settings page.

## Usage

### Issue Page Example

Once configured, the reminder settings appear on the issue page:

<a href="docs/images/issue_page_example.png">
  <img src="docs/images/issue_page_example.png" width="300px" alt="Issue Page Example">
</a>

The **Start Date Reminder Enabled** field controls whether reminders are sent for this issue, and the **Reminder Days Before** field specifies how many days before the start date the email should be sent.

## Running the Reminder

Execute the following Rake task via cron, Windows Task Scheduler, or other job schedulers:

```sh
bundle exec rake start_date_reminder:send_reminders RAILS_ENV=production
```

> Note: If Redmine uses `ActiveJob::QueueAdapters::AsyncAdapter`, this plugin sends reminder emails with `deliver_now` during task execution to avoid losing queued emails when the one-shot Rake process exits.
>
> You can force immediate delivery regardless of queue adapter by setting:
>
> ```sh
> START_DATE_REMINDER_FORCE_IMMEDIATE=1 bundle exec rake start_date_reminder:send_reminders RAILS_ENV=production
> ```

### Linux/macOS (Cron)

Example cron entry (runs every day at 8:00 AM):

```
0 8 * * * cd /path/to/redmine && bundle exec rake start_date_reminder:send_reminders RAILS_ENV=production
```

### Windows (Task Scheduler)

Create a scheduled task with the following steps:

1. Open **Task Scheduler** and create a new basic task
2. Set the trigger to run daily at your desired time (e.g., 8:00 AM)
3. For the action, set:
   - **Program/Script**: Your Ruby executable or a batch script that runs `bundle exec rake start_date_reminder:send_reminders RAILS_ENV=production`
   - **Start in**: `C:\path\to\redmine`

The exact setup depends on your Ruby installation method (RubyInstaller, WSL, etc.). Refer to your Redmine setup documentation for the correct Ruby executable path and how to run Rake tasks on Windows.

## License

This plugin is released under the GPLv2 License. See [LICENSE](LICENSE) for details.
