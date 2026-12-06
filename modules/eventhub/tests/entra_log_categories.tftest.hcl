mock_provider "azurerm" {
  mock_data "azurerm_subscription" {
    defaults = {
      id              = "/subscriptions/87654321-4321-4321-4321-210987654321"
      subscription_id = "87654321-4321-4321-4321-210987654321"
      tenant_id       = "12345678-1234-1234-1234-123456789012"
    }
  }

  mock_data "azurerm_client_config" {
    defaults = {
      object_id       = "00000000-0000-0000-0000-000000000001"
      tenant_id       = "12345678-1234-1234-1234-123456789012"
      subscription_id = "87654321-4321-4321-4321-210987654321"
    }
  }

  mock_data "azurerm_resource_group" {
    defaults = {
      id       = "/subscriptions/87654321-4321-4321-4321-210987654321/resourceGroups/existing-rg"
      location = "eastus"
    }
  }

  mock_data "azurerm_eventhub_namespace" {
    defaults = {
      id = "/subscriptions/87654321-4321-4321-4321-210987654321/resourceGroups/existing-rg/providers/Microsoft.EventHub/namespaces/existing-ns"
    }
  }
}

mock_provider "azuread" {
  mock_data "azuread_client_config" {
    defaults = {
      object_id = "00000000-0000-0000-0000-000000000002"
    }
  }

  mock_data "azuread_service_principal" {
    defaults = {
      object_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}

variables {
  tenant_id                              = "12345678-1234-1234-1234-123456789012"
  infrastructure_subscription_id         = "87654321-4321-4321-4321-210987654321"
  onboarding_service_principal_client_id = "11111111-1111-1111-1111-111111111111"
  resource_suffix                        = "test"
}

run "defaults_keep_existing_categories" {
  command = plan

  assert {
    condition     = length(azurerm_monitor_aad_diagnostic_setting.integration) == 1
    error_message = "Entra ID diagnostic setting should be created by default."
  }

  assert {
    condition = toset([
      for log in azurerm_monitor_aad_diagnostic_setting.integration[0].enabled_log : log.category
    ]) == toset(["AuditLogs", "SignInLogs"])
    error_message = "Defaults must only enable AuditLogs and SignInLogs."
  }
}

run "service_principal_sign_in_logs" {
  command = plan

  variables {
    diagnostic_setting_enable_entra_service_principal_sign_in_logs = true
  }

  assert {
    condition = toset([
      for log in azurerm_monitor_aad_diagnostic_setting.integration[0].enabled_log : log.category
    ]) == toset(["AuditLogs", "SignInLogs", "ServicePrincipalSignInLogs"])
    error_message = "ServicePrincipalSignInLogs should be added."
  }
}

run "managed_identity_sign_in_logs" {
  command = plan

  variables {
    diagnostic_setting_enable_entra_managed_identity_sign_in_logs = true
  }

  assert {
    condition = toset([
      for log in azurerm_monitor_aad_diagnostic_setting.integration[0].enabled_log : log.category
    ]) == toset(["AuditLogs", "SignInLogs", "ManagedIdentitySignInLogs"])
    error_message = "ManagedIdentitySignInLogs should be added."
  }
}

run "graph_activity_logs" {
  command = plan

  variables {
    diagnostic_setting_enable_entra_microsoft_graph_activity_logs = true
  }

  assert {
    condition = toset([
      for log in azurerm_monitor_aad_diagnostic_setting.integration[0].enabled_log : log.category
    ]) == toset(["AuditLogs", "SignInLogs", "MicrosoftGraphActivityLogs"])
    error_message = "MicrosoftGraphActivityLogs should be added."
  }
}

run "all_opt_in_categories_ordered" {
  command = plan

  variables {
    diagnostic_setting_enable_entra_service_principal_sign_in_logs = true
    diagnostic_setting_enable_entra_managed_identity_sign_in_logs  = true
    diagnostic_setting_enable_entra_microsoft_graph_activity_logs  = true
  }

  assert {
    condition = local.diagnostic_setting_entra_log_categories == tolist([
      "AuditLogs",
      "SignInLogs",
      "ServicePrincipalSignInLogs",
      "ManagedIdentitySignInLogs",
      "MicrosoftGraphActivityLogs",
    ])
    error_message = "Categories must be the base list followed by SP, MI and Graph in that order."
  }

  assert {
    condition     = length(azurerm_monitor_aad_diagnostic_setting.integration[0].enabled_log) == 5
    error_message = "Exactly five categories should be enabled."
  }
}

run "custom_base_list_is_kept" {
  command = plan

  variables {
    diagnostic_setting_entra_log_categories                       = ["SignInLogs"]
    diagnostic_setting_enable_entra_microsoft_graph_activity_logs = true
  }

  assert {
    condition     = local.diagnostic_setting_entra_log_categories == tolist(["SignInLogs", "MicrosoftGraphActivityLogs"])
    error_message = "A custom base list must be kept and the opt-in category appended."
  }
}

run "duplicate_base_categories_are_removed" {
  command = plan

  variables {
    diagnostic_setting_entra_log_categories = ["AuditLogs", "AuditLogs"]
  }

  assert {
    condition     = local.diagnostic_setting_entra_log_categories == tolist(["AuditLogs"])
    error_message = "Duplicate categories must be removed."
  }
}

run "opt_in_category_rejected_in_base_list" {
  command = plan

  variables {
    diagnostic_setting_entra_log_categories = ["AuditLogs", "MicrosoftGraphActivityLogs"]
  }

  expect_failures = [
    var.diagnostic_setting_entra_log_categories,
  ]
}

run "existing_eventhub_warns_and_creates_nothing" {
  command = plan

  variables {
    use_existing_eventhub                                         = true
    resource_group_name                                           = "existing-rg"
    eventhub_name                                                 = "existing-eh"
    eventhub_namespace_name                                       = "existing-ns"
    diagnostic_setting_enable_entra_microsoft_graph_activity_logs = true
  }

  assert {
    condition     = length(azurerm_monitor_aad_diagnostic_setting.integration) == 0
    error_message = "No Entra ID diagnostic setting is managed with an existing Event Hub."
  }

  expect_failures = [
    check.entra_opt_in_categories_applied,
  ]
}

run "entra_disabled_warns_and_creates_nothing" {
  command = plan

  variables {
    diagnostic_setting_enable_entra_logs                           = false
    diagnostic_setting_enable_entra_service_principal_sign_in_logs = true
  }

  assert {
    condition     = length(azurerm_monitor_aad_diagnostic_setting.integration) == 0
    error_message = "No Entra ID diagnostic setting when Entra logs are disabled."
  }

  expect_failures = [
    check.entra_opt_in_categories_applied,
  ]
}
