/** @description Provider-independent Named Credential and DPoP URL helpers. */
global with sharing class RstDPoP {
    /** @description Build a store identity from caller-supplied provider identifiers and a token endpoint. */
    global static oauth.NonceContext nonceContext(String prefix, String provider, String clientId,
        String tokenEndpoint, String certificateName){
        return oauth.NonceStore.createContext(prefix, provider, clientId, tokenOrigin(tokenEndpoint),
            oauth.DPoPKey.thumbprintFromCertificate(certificateName));
    }

    /** @description Resolve and validate the Named Credential used for the actual callout. */
    global static String namedCredentialUrl(String credentialName){
        try{
            return credentialUrl(ConnectApi.NamedCredentials.getNamedCredential(credentialName));
        }catch(ConnectApi.ConnectApiException e){
            throw new Rst.RestUtilException('Unable to resolve Named Credential metadata inside REST Util: '
                + e.getMessage() + ' Resolve it in the caller and pass setDPoPNamedCredential(details), '
                + 'or explicitly supply setBaseUrl(url).');
        }
    }

    /** @description Validate caller-resolved metadata without repeating the ConnectApi lookup. */
    global static String credentialUrl(ConnectApi.NamedCredential credential){
        return checkedCredentialUrl(credential);
    }

    @TestVisible
    private static String checkedCredentialUrl(ConnectApi.NamedCredential credential){
        if(credential == null || credential.calloutOptions == null){
            throw new Rst.RestUtilException('DPoP Named Credential configuration is unavailable.');
        }
        if(credential.calloutOptions.generateAuthorizationHeader != false){
            throw new Rst.RestUtilException('Disable Generate Authorization Header on the DPoP Named Credential.');
        }
        if(credential.calloutOptions.allowMergeFieldsInHeader != true){
            throw new Rst.RestUtilException('Enable Allow Formulas in HTTP Header on the DPoP Named Credential.');
        }
        String url = oauth.DPoPProof.targetUri(credential.calloutUrl);
        if(url != credential.calloutUrl){
            throw new Rst.RestUtilException('DPoP Named Credential base URL must not contain a query or fragment.');
        }
        // Join safely with endpoints beginning with /, including credentials with a base path.
        while(url.endsWith('/')){ url = url.substring(0, url.length() - 1); }
        return url;
    }

    @TestVisible
    private static String tokenOrigin(String endpoint){
        oauth.DPoPProof.targetUri(endpoint);
        Url parsed = new Url(endpoint);
        Integer port = parsed.getPort();
        return parsed.getProtocol() + '://' + parsed.getHost()
            + ((port != -1 && port != 443) ? ':' + port : '');
    }

}
