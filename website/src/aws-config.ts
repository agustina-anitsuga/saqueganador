// Cognito config for aws-amplify (the client library — still supported; only
// the Amplify Gen 1 CLI/backend was retired). Replaces the aws-exports.js that
// `amplify push` used to generate. The user pool is managed by the
// `saqueganador` SAM stack (../template.yaml, outputs UserPoolId /
// UserPoolClientId); mobile/src/config/env.ts uses the same pool and client.
const awsConfig = {
  aws_project_region: 'us-east-1',
  aws_cognito_region: 'us-east-1',
  aws_user_pools_id: 'us-east-1_1zv8qzlMB',
  aws_user_pools_web_client_id: 'g8cdtkkv398vqfq69lpsctssb',
  oauth: {},
  aws_cognito_username_attributes: ['EMAIL'],
  aws_cognito_social_providers: [],
  aws_cognito_signup_attributes: ['EMAIL', 'PREFERRED_USERNAME'],
  aws_cognito_mfa_configuration: 'OFF',
  aws_cognito_mfa_types: ['SMS'],
  aws_cognito_password_protection_settings: {
    passwordPolicyMinLength: 8,
    passwordPolicyCharacters: [],
  },
  aws_cognito_verification_mechanisms: ['EMAIL'],
};

export default awsConfig;
