# Lightweight - REST Util
A lightweight Apex utility for executing (Salesforce) REST based APIs

## Description
This is very lightweight REST API utility designed to work with Salesforce and Data Cloud REST APIs, yet is flexible enough be used for any type of REST based API call.
It is focussed around OAuth 2.0 authenticated APIs with a Bearer token as authentication and should ideally be used in combination with a logging / retry library.

This utility handles the standard Salesforce API status codes 200, 201, 400, 401, 404, 405, 415 and 500 HTTP Response status codes and supports the Data Cloud specifc API status codes 202, 409, 422, 429 as well.

It will handle the error response codes by throwing an ```utl.RestUtilException``` with the error message(s) from the reponse that the consuming code can handle accordingly.

It's designed to work with method chaining so that full callouts can be performed in a single line without the need for verbose class construction on larger configurations.

## Dependency - Package Info
Install the following managed dependencies before installing this package.

| Info | Value |
|---|---|
|Name|Lightweight - Apex Unit Test Util v2|
|Version|2.9.0-1|
|Managed Installation URL | */packaging/installPackage.apexp?p0=04tP3000002MBWjIAO*
|Github URL | https://github.com/jfwberg/lightweight-apex-unit-test-util-v2

| Info | Value |
|---|---|
|Name|Lightweight - OAuth DPoP Util|
|Version|0.1.0-3|
|Namespace|`oauth`|
|Managed Installation URL | */packaging/installPackage.apexp?p0=04tP3000002MBTVIA4*|
|Github URL | https://github.com/jfwberg/lightweight-oauth-dpop-util|

## REST Util - Package info
| Info | Value |
|---|---|
|Name|Lightweight - Apex REST Util|
|Version|0.15.0-6|
|Managed Installation URL | */packaging/installPackage.apexp?p0=04tP3000002MBrhIAG*


## DPoP resource calls

### Provider-independent configuration

```apex
HttpResponse response = new utl.Rst('Home_Org', true)
    .setDPoP('Home_Org_DPoP')
    .setEndpoint('/limits')
    .call()
    .getResponse();
```

Supply the certificate unique name used to bind the access token. The library
resolves the actual URL from the Named Credential, validates its header options,
and generates each request proof. No Auth Provider package or metadata is required.
Use the one-argument constructor for non-Salesforce APIs and supply their resource path.
The Named Credential must already hold a DPoP-bound access token.

Optionally supply `.setDPoPNonce(nonce)` or `.setDPoPNonceContext(context, shared)`.
Store context identifiers must match the nonce writer; they cannot be guessed from
a resource URL or certificate. Shared scope must be explicitly selected.
Without a store context, no nonce-store permissions or reads are needed.
Explicit nonce challenges are retried once with a fresh proof.

| DPoP input | Source or fluent setter |
|---|---|
| Actual resource base URL | Named Credential; optionally override with `setBaseUrl(url)` |
| Header formula settings | Validated on the Named Credential |
| Stored access token | Named Credential; alternatively `setBearerToken(token)` for direct calls |
| HTTP method and resource path | `setMethod(method)` and `setEndpoint(path)` |
| DPoP signing certificate | `setDPoP(certificateName)` |
| Initial nonce | Optional `setDPoPNonce(nonce)` |
| Nonce-store context and scope | Optional `setDPoPNonceContext(...)` |
| Response nonce persistence | `setDPoPNonceTtlSeconds(seconds)`, disabled by default; requires context |
| Automatic nonce-challenge retry | `setDPoPNonceRetry(enabled)`, default true |

For nonce storage, supply the same identity values used by any nonce writer:

```apex
utl.Rst request = new utl.Rst('Home_Org', true)
    .setDPoP('Home_Org_DPoP')
    .setDPoPNonceContext(
        'my-integration',          // Writer's context prefix
        'my-provider',             // Writer's provider identifier
        'my-client-id',            // OAuth client identifier
        'https://example.com/oauth/token',
        false                     // false: executing user; true: shared store
    )
    .setDPoPNonceTtlSeconds(300)    // Optional local retention limit; enables response publication
    .setEndpoint('/limits');
```

The library derives the token endpoint origin and certificate thumbprint for that
context. These identifiers are examples, not defaults. A resource Named Credential
does not reliably identify an arbitrary nonce writer or its context namespace;
scope is therefore explicit. Alternatively, pass an existing `oauth.NonceContext`.

The client ID is required by the current **nonce-store identity**, not by the
resource proof generator. The OAuth utility hashes the context prefix, provider,
client ID, token origin and certificate thumbprint together; user/shared scope is
handled separately. Readers must supply the same identity as the writer. For the
JWT Bearer integration, this client ID is the JWT issuer used during token acquisition.
It is an identifier, not the client secret.

The client ID could be discovered from linked credential/authentication metadata
where exposed, with an explicit fallback for other authentication flows. REST Util
does not implement that discovery yet. Replacing it with the Named Credential name
would select a different store entry and would not reuse token-acquisition nonces.
A different store-key design is possible, but both the nonce writer and reader
would need to adopt it, with migration and isolation between clients considered.
Calls that use no shared nonce store do not need a client ID; they can rely on
nonce challenges when the server supports that recovery flow.

An explicit `setBaseUrl` affects proof generation, while the actual HTTP destination
still comes from the Named Credential; the override must describe that destination.
Supplying it bypasses automatic ConnectApi metadata lookup. You are then responsible
for the Named Credential's header options and matching URL. If metadata lookup works
from the caller but fails inside the managed library, use
`.setDPoPNamedCredential(ConnectApi.NamedCredentials.getNamedCredential('oauth__Home_Org'))`.
This validates the caller-resolved details and reuses their URL without another lookup
inside REST Util. Keep the constructor's credential name pointed at the same credential.

This source changes the earlier beta shortcut: `setDPoP(String)` now accepts a
certificate name, not an Auth Provider configuration name. The record overload and
provider metadata discovery have been removed. `setDPoP()` requires an earlier
`setDPoPCertificate(...)` call. These changes require a new deployment/build.

### Explicit configuration

Install **Lightweight - OAuth DPoP Util 0.1.0-3** (`04tP3000002MBTVIA4`)
before installing REST Util. Assign its `DPoP_Utilities`
permission set, plus `Nonce_Read_Own` or `Nonce_Read_Shared` when using nonce storage.

Use the same certificate that bound the access token. DPoP is opt-in; existing
Bearer calls retain their authentication behavior.

```apex
// Named Credential: baseUrl must exactly match its configured URL
// (including any base path; omit a trailing slash when endpoint starts with /).
utl.Rst result = new utl.Rst('Remote_Org', true)
    .setBaseUrl('https://example.my.salesforce.com')
    .setDPoPCertificate('DPoP_Key')
    .setEndpoint('/limits')
    .call();

// Caller-owned plaintext token.
utl.Rst direct = new utl.Rst('https://example.my.salesforce.com', accessToken)
    .setDPoPCertificate('DPoP_Key')
    .setEndpoint('/services/data/v68.0/limits')
    .call();
```

For Named Credentials, disable **Generate Authorization Header** and enable header
merge fields/formulas. The utility generates `Authorization: DPoP` and a signed
proof formula with the token hash at execution time. Its current formula helper
supports RSA/RS256 and enforces Salesforce header/formula size limits.

Set an initial nonce with `setDPoPNonce(nonce)`, or call
`setDPoPNonceContext(context, shared)` with an `oauth.NonceContext` constructed
using the same identifiers and certificate thumbprint as the nonce writer.
`shared=true` explicitly reads named-principal storage; `false` reads the executing
user's storage. Context reads occur at the start of `call()` and take precedence
over an explicitly supplied nonce. `setupRequest()` uses the currently supplied
nonce without reading storage.

Proofs are generated for each request setup, using the complete resource URL;
the OAuth utility removes query and fragment from `htu`. DPoP authentication
headers take precedence over custom headers. An explicit `use_dpop_nonce` challenge
with a nonblank `DPoP-Nonce` header triggers at most one retry, even for write
methods. Ordinary authentication failures are not retried. Response handling runs
on the final response.

### Resource response nonce persistence

With a nonce context, enable asynchronous response nonce persistence using
`setDPoPNonceTtlSeconds(300)` (choose 1..86400 seconds for your server). Null
disables publication, the default. This is a local retention limit, not a server
lifetime guarantee. Assign `Nonce_Write_Shared` for shared scope or
`Nonce_Write_Own` for the executing user. REST Util captures nonblank headers
verbatim on challenges and successful responses, then publishes the latest nonce
after the retry, including when the retry throws. A response without a nonce
retains the earlier challenge. Publication errors propagate; accepted publication
does not guarantee asynchronous persistence. Without a context, nonces stay local.

| Configuration | Read scope | Required write permission when TTL is enabled |
|---|---|---|
| `shared=false` | Executing user's nonce (`Nonce_Read_Own`) | `Nonce_Write_Own` |
| `shared=true` | Named-principal nonce (`Nonce_Read_Shared`) | `Nonce_Write_Shared` |

Expiry is measured from receipt of the response, rather than asynchronous delivery.
Only the latest nonblank nonce is published once per `call()`. This includes a final
error response or a challenge when automatic retry is disabled. Blank or absent
headers never clear storage or extend the expiry of a previously stored nonce.
`setupRequest()` alone does not capture or persist responses. Publication failures
raise `RestUtilException`, even if the resource request succeeded; a publication
failure during retry failure handling can replace the original error.

`call()` redacts Authorization and DPoP request headers on success and failure.
`setupRequest()` exposes a live authenticated request for external execution;
handle it as sensitive. Supply a fresh plaintext token before calling the same
instance again. A resource call immediately after authentication or automatic
token renewal can race asynchronous nonce-store delivery; recovery after a final
failure belongs to the caller.

Validation: run `RstTest`, `RstDPoPTest` and `RstNoncePersistenceTest` in an org
with both dependencies installed. Tests cover configuration guards, failure
redaction, opaque nonce rotation, shared/per-user scope, asynchronous event delivery,
expiry calculation and disabled persistence. The persistence tests initialize
isolated nonce storage and assign the dependency's permission sets to the test user.
Before release, exercise both examples with a token-bound certificate and verify
the proof signature, `ath`, method/URL binding, nonce challenge retry, per-user and
shared storage, and Named Credential renewal. These require a configured org and
cannot be established by local source checks.

## Default values
- Timeout     : 120,000ms
- HTTP Method : GET
- Endpoint    : ''
- API Version : 'v60.0' (Salesforce Constructor Only)
- Content-Type: 'application/json;charset=UTF-8'

## Note on Unit tests
You cannot execute the ```Test.setMock()``` class for http callouts in namespaced packages.
To test your callouts made though this utility you need to leverage the ```utl.Mck``` [class and methods](https://github.com/jfwberg/lightweight-apex-unit-test-util-v2).

Example implementation in your *TEST method*:
```java
// Setup the mock response
utl.Mck.setResponse(200, '{"SUCCESS": true}');
```

# Constructors
The basic setup is by constructing a ```util.Rst()``` object and chain methods to set it up, execute it and get the response.
There are several options for calling Salesforce APIs specifically.

### Connect to Home Org
```java
// Base URL    : The current org (Home org) and the 
// BearerToken : The current logged in user's SessionId.(Through a VF page from Aura Context)
// SF Response handling: Enabled
global Rst(Boolean isSalesforce)

// Example
utl.Rst callout = new utl.Rst(true);
```

### Connect to any Org through a Named Credential
```java
// Base URL     : From Named Credential
// Bearer Token : From External Credential
// SF Response handling: Enabled
global Rst(String namedCredential, Boolean isSalesforce)

// Example
utl.Rst callout = new utl.Rst('Home_Org', true);
```

### Call to any OAuth enabled API Using a named credential
```java
// Base URL     : From Named Credential
// Bearer Token : From External Credential
// SF Response handling: Disabled
global Rst(String namedCredential)

// Example
utl.Rst rst = new utl.Rst('namedCredentialName');
```

### Call any API (or Org) using a base URL with OAuth Bearer Token
```java
// Base URL     : From baseUrl variable
// Bearer Token : From bearerToken variable
// SF Response handling: Disabled
global Rst(String baseUrl, String bearerToken)

// Example
utl.Rst rst = new utl.Rst('https://mydomain.my.salesforce.com','[SESSION_ID_VALUE]');
```

### Call any API
```java
// Base URL     : Not set
// Bearer Token : Not set
// SF Response handling: Disabled
global Rst()

// Example
utl.Rst rst = new utl.Rst()
    .setBaseUrl('https://prod.pineapple.tools')
    .setEndpoint('/oauth2/token')
    .setMethod('POST')
    .call();
```


# Methods
## Setter methods
These are all the methods to setup the REST request
```java
// Set the base URL  (i.e. https://mydomain.my.salesforce.com)
setBaseUrl(String baseUrl)

// Sets the value for the 'Authorization' Header to the value of 'Bearer bearerToken'
setBearerToken(String bearerToken)

// When true the endpoint value will prefixed with /services/data/[API_VERSION]
setHandleSfEndpoint(Boolean handleSfEndpoint)

// If this is set to true, the code will handle the API Response
// like a response that comes from a Salesforce API and will throw
// an exception on any known error responses
setHandleSfResponse(Boolean handleSfResponse)

// Set the HTTP Method, (defaults to GET)
setMethod(String method)

// Set a custom api version for a Salesforce API like 'v60.0'
setApiVersion(String apiVersion)

// Set the endpoint (i.e. /services/data/v60.0/sobjects/account/describe)
setEndpoint(String endpoint)

// Ability to set a custom timeout value (defaults to 120,000)
setTimeout(Integer timeout)

// Set the value of a PUT, POST or PATCH request type
setBody(String body)

// If you want to remove a header set the value to null
// Customer headers will override default headers
setHeader(String key, String value)

// Method to set a mockResponseIdentifier so you can specify what utl.Mck instance is returned
// This is option for Apex testing and required when you work with multiple calls in the same logic
// Match mockResponseIdentifier in the utl.Mck.addResponse(mockResponseIdentifier,200,payload)
setMockResponseIdentifier(String mockResponseIdentifier)

// Sets the X-PrettyPrint header to value to '1' or '0'
// Should be turned off in production, but can be used for 
setPrettyPrintHeader(Boolean prettyPrint)

// Method to set an X-Request-ID header, set to NULL to auto generate a GUID
setRequestIdHeader(String requestId)

// Method to set an X-Correlation-ID header, set to NULL to auto generate a GUID
setCorrelationIdHeader(String correlationId)

// Sets the content type to 'text/xml; charset=UTF-8;' for the use with the SOAP API
setContentTypeHeaderToXml()

// Sets the content type to 'application/x-www-form-urlencoded'
// Sets the method to 'POST'
// Sets the body to a URL Encoded query String based on the parameter value map input
setContentTypeHeaderToFormUrlEncoded(Map<String,String> parameterValueMap)
```


## Support methods
These methods are run after you have set up your request using the setter methods. It will generate the request and/or execute the REST callout.
```java
// Set up the request, but do not call the endpoint
// Not required when you use the call() method, this is mainly used for debugging
// or if you want to handle the request using a different library
setupRequest()

// Executes the HTTP Request. This method automatically runs setupRequest() so no need to
// call that method separately
call()
```


## Getter methods
These methods are used AFTER you have executed your REST callout or you have setup your request.
```java
// Returns the HttpRequest object, this can be used for debugging or custom execution / logging
HttpRequest getRequest()

// Returns the HttpResponse object, this can be used for handling the response in whatever way required
HttpResponse getResponse()

String getRequestId()

String getCorrelationId()

// The number of milli-seconds the callout took, for debugging / performance purposes
Integer getExecutionTime()

// Method to get a VF API enabled session Id for local session.
// Calls a VF page and extracts the session Id, this is quite a hack but allowed in AppExchange reviews
// It is required for lightning components to communicate with the Salesforce API directy
// Ideally you would always use a Named credential for each connection, even to the local (home) org
String getApiEnabledSessionId()
```


## Utility methods
These methods are static methods that have nothing to do with the Rst Object instance it self.
These are truly utility methods that can be used for custom REST related set ups.
```java


// Method for encoding a Blob into a Base64 URL encoded String
// Mainly used for generating a JWS
String utl.Rst.base64UrlEncode(Blob input)

// Method to validate named credential(s) exists in the metadata.
// Throws an utl.Rst.NamedCredentialException in case a NC does not exist
void utl.Rst.validateNamedCredentials(Set<String> developerNames)

// Method to generate a GUID that is compliant with the standards
String utl.Rst.guid() 

// Method to convert a key/value map into a URL encoded parameter query string that
// can be used with url-encoded forms or get queries
String utl.Rst.urlParameterQueryString(Map<String,String> parameterValueMap)
```


# Examples
## Success Examples
```java
/**
 * Example 01:  Call a Salesforce API with a Named Credential
 *              - SF Error responses are handled by the utility
 *              - The base URL is managed by the named credential
 *              - The endpoint base url is set automatically (/services/data/[apiversion])
 *              - Authorization header is managed by the named credential
 */
try{
    // Constructor with Named Credential Name and a Boolean indicator, it is a Salesforce Org
    // The named credential can point to the home org as well.
    utl.Rst callout = new utl.Rst('namedCredentialName', true)
    	.setEndpoint('/sobjects/account/describe')
    	.setMethod('GET')
    	.call();
    
    String  responseBody  = callout.getResponse().getBody();
    Integer executionTime = callout.getExecutionTime();

}catch(utl.Rst.RestUtilException e){
    System.debug('\n\n' + e.getMessage() + '\n\n');
}


/**
 * Example 02:  Call a Salesforce API on the Home Org
 *              - SF Error responses are handled by the utility
 *              - The base URL is set to the current org's my domain url
 *              - The endpoint base url is set automatically (/services/data/[apiversion])
 *              - Authorization header is set to the session Id taken from the logged in user
 */
try{
    // Constructor with the Boolean indicator it is the Salesforce Home Org
    // Optionally we set the API version to a custom version
    utl.Rst callout = new utl.Rst(true)
    	.setEndpoint('/sobjects/account/describe')
        .setApiVersion('v60.0')
        .setHeader('X-PrettyPrint', '1')
    	.call();
    
    String  responseBody  = callout.getResponse().getBody();
    Integer executionTime = callout.getExecutionTime();
    
}catch(utl.Rst.RestUtilException e){
    System.debug('\n\n' + e.getMessage() + '\n\n');
}


/**
 * Example 03:  Call ANY api without anything configured
 *              - No response handling
 *              - Base URL needs to be set manually
 *              - Authorization header needs to be set manually
 */
try{
    // Constructor without any parameters
    utl.Rst callout = new utl.Rst()
        .setBaseUrl('https://prod.pineapple.tools')
        .setEndpoint('/oauth2/token')
        .setBearerToken('token_goes_here')
    	.setMethod('POST')
        .setBody('{"apiKey" : "api_key_goes_here"}')
        .setHeader('debug', '1')
    	.call();
    
    String  responseBody  = callout.getResponse().getBody();
    Integer executionTime = callout.getExecutionTime();

}catch(utl.Rst.RestUtilException e){
    System.debug('\n\n' + e.getMessage() + '\n\n');
}


/**
 * Example 04:  Call ANY api using a named credential
 *              - No response handling
 *              - Base URL is managed by the named credential
 *              - Authorization header is managed by the named credential
 */
try{
    // Constructor with the Boolean indicator it is the Salesforce Home Org
    utl.Rst callout = new utl.Rst('namedCredentialName')
        .setEndpoint('/api/echo')
    	.call();
    
    String  responseBody  = callout.getResponse().getBody();
    Integer executionTime = callout.getExecutionTime();

}catch(utl.Rst.RestUtilException e){
    System.debug('\n\n' + e.getMessage() + '\n\n');
}


/**
 * Example 05:  Call ANY api with an OAuth authrization
 *              - No response handling
 *              - Base URL is set through the input variable
 *              - Authorization header is set through the input variable
 */
try{
    // Constructor with the baseURl and bearerToken variables to connect to any enpoinnt that requires a token
    utl.Rst callout = new utl.Rst(URL.getOrgDomainUrl().toExternalForm(),UserInfo.getSessionId())
        .setEndpoint('/services/data/v60.0/sobjects/accounts/describe')
    	.call();
    
    String  responseBody  = callout.getResponse().getBody();
    Integer executionTime = callout.getExecutionTime();

}catch(utl.Rst.RestUtilException e){
    System.debug('\n\n' + e.getMessage() + '\n\n');
}



/**
 * Example 06:  Call Salesforce API without error handling and without API prefix
 *              - SF Error responses need to be handle manually
 *              - The endpoint needs to be set fully by the user, this allows for calling an OAuth endpoint
 */
try{
    
    utl.Rst callout = new utl.Rst(true)
        .setHandleSfEndpoint(false) // Disable the salesforce base endpoint
        .setHandleSfResponse(false) // Disable any error handling
    	.setEndpoint('/services/data/v60.0/sobjects/account/describe')
    	.setMethod('GET')
    	.call();
    
    String  responseBody  = callout.getResponse().getBody();
    Integer executionTime = callout.getExecutionTime();

}catch(utl.Rst.RestUtilException e){
    System.debug('\n\n' + e.getMessage() + '\n\n');
}
```

## Error Examples
```java
/**
 * Example 01:  Force a salesforce Error Object response, by calling the token endpoint
 *              This returns a 400 with an OAuth2 error response object
 */
try{
    utl.Rst callout = new utl.Rst(true)
        .setHandleSfEndpoint(false) // We do not want set the base URL in this case
        .setEndpoint('/services/oauth2/token')
        .call();
}catch(utl.Rst.RestUtilException e){
    // unsupported_grant_type :: grant type not supported
    System.debug(e.getMessage());
}



/**
 * Example 02:  Force a salesforce Error Object List response, by calling an invalid sObject
 */
try{
    utl.Rst callout = new utl.Rst(true)
        .setEndpoint('/sobjects/InvalidSObject')
        .call();
}catch(utl.Rst.RestUtilException e){
    // NOT_FOUND :: The requested resource does not exist
    System.debug(e.getMessage());
}


/**
 * Example 03:  Force a non-JSON Salesforce response
 *              This returns a 404 with an HTML page as an example
 */
try{
    utl.Rst callout = new utl.Rst(true)
        .setHandleSfEndpoint(false) // We do not want set the base URL in this case
        .setEndpoint('/htmlerrorpage')
        .call();
}catch(utl.Rst.RestUtilException e){
    // Unexpected character ('<' (code 60)): expected a valid value
    System.debug((e.getMessage().length() > 100) ? (e.getMessage().substring(0,100) + '[...]') : e.getMessage());
}
```

## Data Cloud Examples
```java
    /**
     * Example 01:  Call the data cloud ingestion api through a named credential
     *              with Salesforce error handling enabled, endpoint comes from Named credential
     */
    // Execute the call out for a specific named credential
    utl.Rst callout = new utl.Rst('[NAMED_CREDENTIAL_NAME]')
    .setHandleSfResponse(true) // Handle the response automatically
    .setEndpoint('/api/v1/ingest/sources/ingestionConnectorName/objectName')
    .setMethod('POST')
    .setBody('{... payload ...}')
    .call();


    /**
     * Example 02:  Call the data cloud query api through a named credential
     *              with Salesforce error handling enabled, endpoint comes from Named credential     
     */
    // Execute the call out for a specific named credential
    utl.Rst callout = new utl.Rst('[NAMED_CREDENTIAL_NAME]')
    .setHandleSfResponse(true) // Handle the response automatically
    .setEndpoint('/api/v2/query')
    .setMethod('POST')
    .setBody('{"sql" : "select 1"}')
    .call();

```
