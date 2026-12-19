function hash = md5File(file)
%MD5FILE Lower-case hexadecimal MD5 checksum of a file.
digest = java.security.MessageDigest.getInstance('MD5');
fid = fopen(file, 'r');
assert(fid > 0, 'Cannot open %s.', file);
closeFile = onCleanup(@() fclose(fid));
while true
    block = fread(fid, 16*2^20, '*uint8');
    if isempty(block), break; end
    digest.update(typecast(block, 'int8'));
end
bytes = typecast(digest.digest(), 'uint8');
hash = string(lower(reshape(dec2hex(bytes, 2).', 1, [])));
end
