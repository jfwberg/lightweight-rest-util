@IsTest
private class RstDPoPTest {
    @IsTest(SeeAllData=true)
    static void missingCredentialExplainsCallerResolvedAlternative(){
        try{
            RstDPoP.namedCredentialUrl('REST_Util_Missing_Credential');
            Assert.fail('Missing Named Credential metadata must fail.');
        }catch(Rst.RestUtilException e){
            Assert.isTrue(e.getMessage().contains('setDPoPNamedCredential'), e.getMessage());
        }
    }

    @IsTest
    static void tokenOriginsMatchProvider(){
        Assert.areEqual('https://example.com', RstDPoP.tokenOrigin('https://example.com/services/oauth2/token?x=y'));
        Assert.areEqual('https://example.com', RstDPoP.tokenOrigin('https://example.com:443/token'));
        Assert.areEqual('https://example.com:8443', RstDPoP.tokenOrigin('https://example.com:8443/token'));
        try{
            RstDPoP.tokenOrigin('http://example.com/token');
            Assert.fail('Non-HTTPS token endpoints must fail.');
        }catch(oauth.NonceStoreException e){
            Assert.isTrue(e.getMessage().contains('DPOP_INVALID_URI'));
        }
    }

    private static ConnectApi.NamedCredential credential(){
        ConnectApi.NamedCredential value = new ConnectApi.NamedCredential();
        value.calloutUrl = 'https://example.com/base/';
        value.calloutOptions = new ConnectApi.NamedCredentialCalloutOptions();
        value.calloutOptions.generateAuthorizationHeader = false;
        value.calloutOptions.allowMergeFieldsInHeader = true;
        return value;
    }

    @IsTest
    static void validateCredentialOptionsAndUrl(){
        ConnectApi.NamedCredential value = credential();
        Assert.areEqual('https://example.com/base', RstDPoP.checkedCredentialUrl(value));
        Assert.isNotNull(new Rst('Remote').setDPoPNamedCredential(value).setDPoP('Key'));
        value.calloutOptions.generateAuthorizationHeader = true;
        try{
            RstDPoP.checkedCredentialUrl(value);
            Assert.fail('Automatic Authorization must fail.');
        }catch(Rst.RestUtilException e){
            Assert.isTrue(e.getMessage().contains('Disable Generate Authorization'));
        }
        value.calloutOptions.generateAuthorizationHeader = false;
        value.calloutOptions.allowMergeFieldsInHeader = false;
        try{
            RstDPoP.checkedCredentialUrl(value);
            Assert.fail('Disabled formulas must fail.');
        }catch(Rst.RestUtilException e){
            Assert.isTrue(e.getMessage().contains('Enable Allow Formulas'));
        }
        value.calloutOptions.allowMergeFieldsInHeader = true;
        value.calloutUrl = 'https://example.com/?x=y';
        try{
            RstDPoP.checkedCredentialUrl(value);
            Assert.fail('Query in base URL must fail.');
        }catch(Rst.RestUtilException e){
            Assert.isTrue(e.getMessage().contains('query or fragment'));
        }
        try{
            RstDPoP.checkedCredentialUrl(null);
            Assert.fail('Missing credential must fail.');
        }catch(Rst.RestUtilException e){
            Assert.isTrue(e.getMessage().contains('unavailable'));
        }
    }

    @IsTest
    static void genericConfigurationNeedsNoProviderMetadata(){
        Rst callout = new Rst('Remote');
        Assert.areEqual(callout, callout.setDPoP('DPoP_Key'));
        Assert.isNotNull(new Rst('Remote').setDPoPCertificate('DPoP_Key').setDPoP());
        try{
            new Rst('Remote').setDPoP();
            Assert.fail('A certificate must be supplied explicitly.');
        }catch(Rst.RestUtilException e){
            Assert.isTrue(e.getMessage().contains('certificate unique name'));
        }
        try{
            new Rst('Remote').setDPoP(' ');
            Assert.fail('Blank certificates must fail.');
        }catch(Rst.RestUtilException e){
            Assert.isTrue(e.getMessage().contains('certificate unique name'));
        }
    }

    @IsTest
    static void nonceStorageRequiresCertificateAndExplicitScope(){
        try{
            new Rst('Remote').setDPoPNonceContext('custom', 'provider', 'client', 'https://example.com/token', false);
            Assert.fail('The key identity requires a certificate.');
        }catch(Rst.RestUtilException e){
            Assert.isTrue(e.getMessage().contains('certificate before'));
        }
        try{
            new Rst('Remote').setDPoP('Key').setDPoPNonceContext('custom', 'provider', 'client', 'https://example.com/token', null);
            Assert.fail('Storage scope must be explicit.');
        }catch(Rst.RestUtilException e){
            Assert.isTrue(e.getMessage().contains('explicitly'));
        }
    }
}
