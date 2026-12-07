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

run "accepts_workload_sign_in_and_graph_activity_categories" {
  command = plan

  variables {
    diagnostic_setting_entra_log_categories = [
      "AuditLogs",
      "SignInLogs",
      "ServicePrincipalSignInLogs",
      "ManagedIdentitySignInLogs",
      "MicrosoftGraphActivityLogs",
    ]
  }

  assert {
    condition = toset([
      for log in azurerm_monitor_aad_diagnostic_setting.integration[0].enabled_log : log.category
    ]) == toset(["AuditLogs", "SignInLogs", "ServicePrincipalSignInLogs", "ManagedIdentitySignInLogs", "MicrosoftGraphActivityLogs"])
    error_message = "AuditLogs, SignInLogs, ServicePrincipalSignInLogs, ManagedIdentitySignInLogs and MicrosoftGraphActivityLogs should all be enabled."
  }
}

run "rejects_unknown_category" {
  command = plan

  variables {
    diagnostic_setting_entra_log_categories = ["AuditLogs", "NonInteractiveUserSignInLogs"]
  }

  expect_failures = [
    var.diagnostic_setting_entra_log_categories,
  ]
}
