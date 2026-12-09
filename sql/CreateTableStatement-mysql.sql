-- Requires MySQL 5.7 or later: the config columns are JSON.

CREATE TABLE alarm_template (
    id                  BIGINT AUTO_INCREMENT PRIMARY KEY,
    service_name        VARCHAR(255)    NOT NULL,
    name                VARCHAR(255)    NOT NULL,
    description         VARCHAR(1000),
    deleted             TINYINT(1)      NOT NULL DEFAULT 0,
    updated_at          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_template_service (service_name, deleted)
);

CREATE TABLE alarm_template_item (
    id                  BIGINT AUTO_INCREMENT PRIMARY KEY,
    template_id         BIGINT          NOT NULL,
    name                VARCHAR(255)    NOT NULL,
    description         VARCHAR(1000),
    severity            VARCHAR(20)     NOT NULL,
    data_source         VARCHAR(50)     NOT NULL,
    check_interval_sec  INT             NOT NULL DEFAULT 600,
    action_interval_sec INT             NOT NULL DEFAULT 1800,
    conditions          JSON            NOT NULL,
    filters             JSON,
    deleted             TINYINT(1)      NOT NULL DEFAULT 0,
    updated_at          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_item_template_datasource (template_id, deleted, data_source)
);

-- A rule targets an application by service, name and type rather than by an id,
-- so it is not tied to any single registry's identifier space; the type decides
-- which registry resolves it. Name and description live in
-- alarm_rule_local_config with the other per-rule overrides.
CREATE TABLE alarm_rule_v2 (
    id                  BIGINT AUTO_INCREMENT PRIMARY KEY,
    service_name        VARCHAR(255)    NOT NULL,
    application_name    VARCHAR(255)    NOT NULL,
    application_type    VARCHAR(30)     NOT NULL,
    data_source         VARCHAR(50)     NOT NULL,
    template_item_id    BIGINT,
    enabled             TINYINT(1)      NOT NULL DEFAULT 1,
    updated_at          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_rule_template_item_enabled (template_item_id, enabled),
    -- The rule list and the application cleanup both filter on these three.
    INDEX idx_rule_application (service_name, application_name, application_type)
);

-- Everything a rule overrides. For a template-linked rule a NULL column means
-- "inherit the bundle item's value"; a standalone rule stores its whole config here.
CREATE TABLE alarm_rule_local_config (
    rule_id             BIGINT PRIMARY KEY,
    name                VARCHAR(255),
    description         VARCHAR(1000),
    severity            VARCHAR(20),
    check_interval_sec  INT,
    action_interval_sec INT,
    conditions          JSON,
    filters             JSON
);

CREATE TABLE alarm_notification_channel (
    id                  BIGINT AUTO_INCREMENT PRIMARY KEY,
    service_name        VARCHAR(255)    NOT NULL,
    channel_name        VARCHAR(100)    NOT NULL,
    method_type         VARCHAR(10)     NOT NULL,
    destination         VARCHAR(256)    NOT NULL,
    config              JSON,
    updated_at          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_channel_service (service_name)
);

CREATE TABLE alarm_channel_binding (
    owner_type          VARCHAR(20)     NOT NULL,
    owner_id            BIGINT          NOT NULL,
    channel_id          BIGINT          NOT NULL,

    PRIMARY KEY (owner_type, owner_id, channel_id),
    INDEX idx_channel_binding_channel_owner (channel_id)
);

CREATE TABLE alarm_state (
    rule_id             BIGINT PRIMARY KEY,
    status              VARCHAR(20)     NOT NULL DEFAULT 'NORMAL',
    last_checked_at     DATETIME(3),
    last_fired_at       DATETIME,
    last_notification_enqueued_at DATETIME,
    last_notified_at    DATETIME,
    next_check_at       DATETIME,

    INDEX idx_alarm_state_due (next_check_at)
);

CREATE TABLE alarm_history_v2 (
    id                  BIGINT AUTO_INCREMENT PRIMARY KEY,
    rule_id             BIGINT          NOT NULL,
    event_type          VARCHAR(20)     NOT NULL,
    message             VARCHAR(2000),
    context             JSON,
    created_at          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    INDEX idx_history_rule (rule_id),
    INDEX idx_history_created (created_at)
);

CREATE TABLE alarm_notification_outbox (
    id                  BIGINT AUTO_INCREMENT PRIMARY KEY,
    -- NULL for a change notice, which belongs to no alarm event
    history_id          BIGINT,
    channel_id          BIGINT          NOT NULL,
    method_type         VARCHAR(10)     NOT NULL,
    -- utf8mb4: payloads quote browser error messages and use emoji
    payload             MEDIUMTEXT      CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL,
    status              VARCHAR(16)     NOT NULL DEFAULT 'PENDING',
    attempt_count       TINYINT UNSIGNED NOT NULL DEFAULT 0,
    available_at        DATETIME,
    claim_token         CHAR(32),

    UNIQUE KEY uk_outbox_history_channel (history_id, channel_id),
    INDEX idx_outbox_dispatch (status, available_at),
    INDEX idx_outbox_claim_token (claim_token)
);

-- DROP TABLE user_group;
-- DROP TABLE user_group_member;
-- DROP TABLE puser;
-- DROP TABLE alarm_rule;

CREATE TABLE `user_group` (
    `number` INT(10) UNSIGNED NOT NULL AUTO_INCREMENT,
	`id` VARCHAR(30) NOT NULL,
	PRIMARY KEY (`number`)
);
ALTER TABLE user_group ADD UNIQUE KEY id_idx (id);

CREATE TABLE `user_group_member` (
  `number` INT(10) UNSIGNED NOT NULL AUTO_INCREMENT, 
  `user_group_id` VARCHAR(30) NOT NULL,
  `member_id` VARCHAR(30) NOT NULL,
  PRIMARY KEY (`number`)
);
ALTER TABLE user_group_member ADD UNIQUE KEY user_group_id_member_id_idx (`user_group_id`,`member_id`);
ALTER TABLE user_group_member ADD INDEX member_id_idx (member_id);

CREATE TABLE `puser` (
  `number` INT(10) UNSIGNED NOT NULL AUTO_INCREMENT, 
  `user_id` VARCHAR(30) NOT NULL,
  `name` VARCHAR(150) NOT NULL,
  `department` VARCHAR(150) NOT NULL,
  `phone_country_code` int(10) NOT NULL DEFAULT '0',
  `phonenumber` VARCHAR(100),
  `email` VARCHAR(100),
  PRIMARY KEY (`number`)
);
ALTER TABLE puser ADD UNIQUE KEY user_id_idx (`user_id`);

CREATE TABLE `alarm_rule` (
  `rule_id` INT(10) UNSIGNED NOT NULL AUTO_INCREMENT,
  `application_id` VARCHAR(30) NOT NULL,
  `service_type` VARCHAR(30) NOT NULL,
  `checker_name` VARCHAR(50) NOT NULL,
  `threshold` INT(10) DEFAULT NULL,
  `user_group_id` VARCHAR(30) NOT NULL,
  `sms_send` CHAR(1) DEFAULT NULL,
  `email_send` CHAR(1) DEFAULT NULL,
  `webhook_send` CHAR(1) DEFAULT NULL,
  `notes` VARCHAR(100) DEFAULT NULL,
  PRIMARY KEY (`rule_id`)
);
ALTER TABLE alarm_rule ADD INDEX application_id_checker_name_user_group_id_idx (application_id, user_group_id, checker_name);

CREATE TABLE `alarm_history` (
  `history_id` INT(10) UNSIGNED NOT NULL AUTO_INCREMENT,
  `rule_id` INT(10) UNSIGNED NOT NULL,
  `application_id` VARCHAR(30) NOT NULL,
  `checker_name` VARCHAR(50) NOT NULL,
  `detected` CHAR(1) DEFAULT NULL,
  `sequence_count` INT(10),
  `timing_count` INT(10),
  PRIMARY KEY (`history_id`)
);
ALTER TABLE alarm_history ADD INDEX application_id_checker_name_idx (application_id, checker_name);

CREATE TABLE `agent_statistics` (
  `agent_count` INT(10) UNSIGNED NOT NULL,
  `date_val`DATETIME NOT NULL,
  PRIMARY KEY (`date_val`)
);

CREATE TABLE `webhook` (
  `webhook_id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `alias` VARCHAR(256) NULL,
  `url` VARCHAR(256) NOT NULL,
  `application_id` VARCHAR(127) NULL,
  `service_name` VARCHAR(127) NULL,
  PRIMARY KEY (`webhook_id`)
);

CREATE TABLE `webhook_send` (
  `webhook_send_info_id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `webhook_id` INT UNSIGNED NOT NULL,
  `rule_id` INT UNSIGNED NOT NULL,
  PRIMARY KEY (`webhook_send_info_id`)
);