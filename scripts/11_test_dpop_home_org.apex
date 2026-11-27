// Execute Anonymous after deploying the latest REST Util source.
// Home_Org must already be authenticated with a token bound to Home_Org_DPoP.
// Named Credential: automatic Authorization OFF, header formulas ON.
// Permissions: DPoP_Utilities and Nonce_Read_Shared (or Nonce_Read_Own for per-user).

// These identifiers MUST match those used when the token-acquisition flow saves its nonce.
// This example uses the existing JWT Bearer flow's context prefix, without its metadata/package.
String contextPrefix = 'jwt-bearer-dpop';
String providerName  = 'Home_Org';

// Client ID is a nonce-store identity component, not an input to the resource proof.
// It must match the nonce writer's client ID (JWT issuer for our JWT Bearer flow).
// The OAuth store requires it; substituting the Named Credential name finds a different key.
// A Named Credential does not universally expose it, and REST Util does not discover it yet.
String clientId = 'REPLACE_WITH_OAUTH_CLIENT_ID';
String tokenEndpoint = 'https://REPLACE_WITH_AUTH_SERVER/services/oauth2/token';
Boolean sharedNonce = true; // Named principal; use false for per-user authentication.

Assert.isFalse(clientId.startsWith('REPLACE_') || tokenEndpoint.contains('REPLACE_'),
    'Configure the actual OAuth client ID and token endpoint before running this example.');

// Resolves the resource URL from Home_Org and derives the certificate thumbprint
// and token origin. Reads a valid stored nonce and handles one nonce challenge.
// Resolve metadata in the caller's namespace, then reuse it inside REST Util.
// Use the fully qualified credential name here if it belongs to another namespace.
String credentialName = 'Home_Org';
ConnectApi.NamedCredential credential = ConnectApi.NamedCredentials.getNamedCredential(credentialName);
utl.Rst result = new utl.Rst(credentialName, true)
    .setDPoPNamedCredential(credential)
    .setDPoP('Home_Org_DPoP')
    .setDPoPNonceContext(contextPrefix, providerName, clientId, tokenEndpoint, sharedNonce)
    .setEndpoint('/limits')
    .call();

HttpResponse response = result.getResponse();
System.debug(LoggingLevel.INFO, 'Home_Org DPoP status: ' + response.getStatusCode());
Assert.areEqual(200, response.getStatusCode(), 'Home_Org DPoP resource call failed.');

// Current implementation reads the store but does not persist returned nonces yet.
