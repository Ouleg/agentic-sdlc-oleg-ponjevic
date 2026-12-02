Feature: Keep the generated OpenAPI contract consistent with the domain types

  Scenario: A client built from the contract can run a Simulation
    Given the Rover Service publishes a generated OpenAPI contract
    When I fetch and resolve the OpenAPI contract for simulation
    Then the OpenAPI request returns status 200
    And the contract describes a post operation on /simulate
    And the contract request fields are exactly start, grid and commands
    And the contract response fields are exactly position, heading and blocked
    And the contract blocked move fields are exactly index and reason
    And the contract heading values equal the domain heading values
    And the contract reason values equal the domain blocked reason values
    And a client built from the contract computes the NAV-STORY-001-S1 result
