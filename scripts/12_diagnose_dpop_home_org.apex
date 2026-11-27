// Execute Anonymous. Run once with mode='REST', then in a NEW transaction with
// mode='DIRECT'. Both send only GET /services/data/latest/limits to Home_Org.
// DIRECT bypasses Rst while using the same oauth proof/formula implementation.
// Keep Apex Code logging at INFO to avoid platform variable dumps of secrets.
String mode = 'REST';
String credentialName = 'Home_Org';
String resourcePath = '/services/data/latest/limits';
String certificateName = 'Home_Org_DPoP';
// Optional: supply the exact nonce required by your OAuth server.
String initialNonce;
Assert.isTrue(mode == 'REST' || mode == 'DIRECT', 'Choose REST or DIRECT.');

ConnectApi.NamedCredential credential = ConnectApi.NamedCredentials.getNamedCredential(credentialName);
Assert.isNotNull(credential, 'Named Credential not found.');
Assert.isFalse(credential.calloutOptions.generateAuthorizationHeader,
    'Disable Generate Authorization Header.');
Assert.isTrue(credential.calloutOptions.allowMergeFieldsInHeader,
    'Enable Allow Formulas in HTTP Header.');

// Report header names and classifications only; never print configured values.
List<ConnectApi.CredentialCustomHeader> configuredHeaders = new List<ConnectApi.CredentialCustomHeader>();
if(credential.customHeaders != null){ configuredHeaders.addAll(credential.customHeaders); }
if(credential.externalCredentials != null){
    for(ConnectApi.ExternalCredential externalCredential : credential.externalCredentials){
        System.debug(LoggingLevel.INFO, 'External Credential: ' + externalCredential.developerName
            + '; protocol=' + externalCredential.authenticationProtocol
            + '; status=' + externalCredential.authenticationStatus);
        if(externalCredential.customHeaders != null){
            configuredHeaders.addAll(externalCredential.customHeaders);
        }
    }
}
for(ConnectApi.CredentialCustomHeader header : configuredHeaders){
    System.debug(LoggingLevel.INFO, 'Configured header: ' + header.headerName);
    if('Authorization'.equalsIgnoreCase(header.headerName)){
        String value = header.headerValue;
        System.debug(LoggingLevel.WARN, 'Configured Authorization can conflict with the Apex header. '
            + 'Contains Bearer prefix=' + (value != null && value.toLowerCase().contains('bearer'))
            + '; contains DPoP prefix=' + (value != null && value.toLowerCase().contains('dpop'))
            + '; references OAuthToken=' + (value != null && value.contains('$Credential.OAuthToken')));
    }
    if('DPoP'.equalsIgnoreCase(header.headerName)){
        System.debug(LoggingLevel.WARN, 'Configured DPoP header can conflict with the request-specific Apex proof.');
    }
}

String baseUrl = credential.calloutUrl;
Assert.isFalse(String.isBlank(baseUrl), 'Named Credential URL is required.');
while(baseUrl.endsWith('/')){ baseUrl = baseUrl.substring(0, baseUrl.length() - 1); }
String target = baseUrl + resourcePath;
System.debug(LoggingLevel.INFO, 'Probe mode=' + mode + '; target=' + target);

HttpResponse response;
if(mode == 'REST'){
    response = new utl.Rst(credentialName)
        .setBaseUrl(baseUrl)
        .setDPoP(certificateName)
        .setDPoPNonce(initialNonce)
        .setHandleSfResponse(false)
        .setEndpoint(resourcePath)
        .call().getResponse();
}else{
    String nonce = initialNonce;
    for(Integer attempt = 0; attempt < 2; attempt++){
        HttpRequest request = new HttpRequest();
        request.setMethod('GET');
        request.setEndpoint('callout:' + credentialName + resourcePath);
        request.setHeader('Authorization', oauth.DPoPProof.authorizationFormula());
        request.setHeader('DPoP', oauth.DPoPProof.forNamedCredential('GET', target, certificateName, nonce));
        response = new Http().send(request);
        System.debug(LoggingLevel.INFO, 'Direct attempt=' + (attempt + 1)
            + '; HTTP=' + response.getStatusCode());
        if(attempt == 0 && oauth.DPoPResponse.isNonceChallenge(response)
            && String.isNotBlank(oauth.DPoPResponse.nonce(response))){
            nonce = oauth.DPoPResponse.nonce(response);
            continue;
        }
        break;
    }
}
System.debug(LoggingLevel.INFO, 'Final HTTP=' + response.getStatusCode()
    + '; nonce present=' + String.isNotBlank(oauth.DPoPResponse.nonce(response))
    + '; nonce challenge=' + oauth.DPoPResponse.isNonceChallenge(response));
// Print error identifiers only. Do not print raw bodies, headers, tokens or proofs.
if(response.getStatusCode() >= 400){
    try{
        Object parsed = JSON.deserializeUntyped(response.getBody());
        if(parsed instanceof List<Object>){
            for(Object entry : (List<Object>) parsed){
                Map<String,Object> error = (Map<String,Object>) entry;
                System.debug(LoggingLevel.ERROR, 'Resource error code=' + error.get('errorCode'));
            }
        }else if(parsed instanceof Map<String,Object>){
            System.debug(LoggingLevel.ERROR, 'OAuth error code=' + ((Map<String,Object>) parsed).get('error'));
        }
    }catch(Exception e){
        System.debug(LoggingLevel.ERROR, 'Response body was not a recognized JSON error structure.');
    }
}
System.debug(LoggingLevel.INFO, 'Probe complete; success=' + (response.getStatusCode() == 200));
